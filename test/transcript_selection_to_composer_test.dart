import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/shortcuts_store.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/composer_inline_refs.dart';
import 'package:hermes_android/nextgen/ui/transcript_selection_to_composer.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('quote formatting & composer block insertion', () {
    // Contract ref:
    // - hermes-agent/apps/desktop/src/app/chat/composer/hooks/use-composer-draft.ts:285-288
    // - hermes-agent/apps/desktop/src/lib/keybinds/actions.ts:533 (`mod+l`)
    test(
      'formats single-line, multi-line and CRLF selections as Markdown quotes',
      () {
        expect(formatTranscriptQuoteBlock('   '), '');
        expect(formatTranscriptQuoteBlock('Hello world'), '> Hello world');
        expect(
          formatTranscriptQuoteBlock('Line one\r\n\r\nLine two\n'),
          '> Line one\n>\n> Line two',
        );
      },
    );

    test('inserts quoted block with clean block spacing and caret at end', () {
      final controller = NgComposerController();
      expect(insertQuotedSelectionIntoComposer(controller, '   '), isFalse);
      expect(controller.text, '');

      expect(
        insertQuotedSelectionIntoComposer(controller, 'First finding'),
        isTrue,
      );
      expect(controller.text, '> First finding\n\n');
      expect(
        controller.selection,
        TextSelection.collapsed(offset: controller.text.length),
      );

      controller.text = 'Please explain:';
      expect(
        insertQuotedSelectionIntoComposer(controller, 'Error 404\nNot found'),
        isTrue,
      );
      expect(
        controller.text,
        'Please explain:\n\n> Error 404\n> Not found\n\n',
      );
    });
  });

  group('desktop Cmd/Ctrl+L shortcut & ShortcutsStore conflict guard', () {
    test(
      'platform chord is Cmd+L on macOS, Ctrl+L on Linux/Windows, null on mobile',
      () {
        expect(
          selectionToComposerChordForPlatform(TargetPlatform.macOS),
          const KeyChord(key: LogicalKeyboardKey.keyL, meta: true),
        );
        expect(
          selectionToComposerChordForPlatform(TargetPlatform.linux),
          const KeyChord(key: LogicalKeyboardKey.keyL, ctrl: true),
        );
        expect(
          selectionToComposerChordForPlatform(TargetPlatform.windows),
          const KeyChord(key: LogicalKeyboardKey.keyL, ctrl: true),
        );
        expect(
          selectionToComposerChordForPlatform(TargetPlatform.android),
          isNull,
        );
        expect(selectionToComposerChordForPlatform(TargetPlatform.iOS), isNull);
      },
    );

    test(
      'default ShortcutsStore does not shadow Cmd/Ctrl+L, but a custom remap does',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final store = ShortcutsStore(prefs);

        expect(
          isSelectionToComposerShadowed(store, platform: TargetPlatform.macOS),
          isFalse,
        );
        expect(
          isSelectionToComposerShadowed(store, platform: TargetPlatform.linux),
          isFalse,
        );

        // Remap Search to Cmd+L on macOS -> must NOT be shadowed.
        await store.setChord(
          ShortcutAction.search,
          const KeyChord(key: LogicalKeyboardKey.keyL, meta: true),
        );
        expect(
          isSelectionToComposerShadowed(store, platform: TargetPlatform.macOS),
          isTrue,
        );

        // Remap Search to Ctrl+L on Linux -> must NOT be shadowed.
        await store.setChord(
          ShortcutAction.search,
          const KeyChord(key: LogicalKeyboardKey.keyL, ctrl: true),
        );
        expect(
          isSelectionToComposerShadowed(store, platform: TargetPlatform.linux),
          isTrue,
        );
      },
    );
  });

  group('widget & toolbar integration', () {
    testWidgets(
      'selection toolbar offers Add to chat and inserts quoted block into composer',
      (tester) async {
        final selectionController = TranscriptSelectionController();
        final composer = NgComposerController();
        final composerFocus = FocusNode();
        addTearDown(composerFocus.dispose);

        await tester.pumpWidget(
          _wrap(
            TranscriptSelectionShortcutHost(
              controller: selectionController,
              platformOverride: TargetPlatform.macOS,
              onAddToChat: (text) {
                insertQuotedSelectionIntoComposer(composer, text);
                composerFocus.requestFocus();
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: TranscriptSelectableText(
                      'Hermes returned status 200',
                      key: ValueKey('selectable-msg'),
                    ),
                  ),
                  TextField(
                    key: const ValueKey('composer'),
                    controller: composer,
                    focusNode: composerFocus,
                  ),
                ],
              ),
            ),
          ),
        );

        // Long-press a word to select it and open the selection toolbar.
        final selectable = find.byKey(const ValueKey('selectable-msg'));
        final rect = tester.getRect(selectable);
        final target = Offset(rect.left + 20, rect.center.dy);
        await tester.longPressAt(target);
        await tester.pumpAndSettle();

        // Fallback secondary-click on desktop variants.
        if (find.text('Add to chat').evaluate().isEmpty) {
          final gesture = await tester.startGesture(
            target,
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          );
          await gesture.up();
          await tester.pumpAndSettle();
        }

        expect(find.text('Add to chat'), findsOneWidget);
        await tester.tap(find.text('Add to chat'));
        await tester.pumpAndSettle();

        expect(composer.text, startsWith('> '));
        expect(composer.text.trim(), isNot('>'));
        expect(composerFocus.hasFocus, isTrue);
      },
    );

    testWidgets(
      'TranscriptSelectionArea toolbar offers Add to chat for assistant reply text',
      (tester) async {
        final selectionController = TranscriptSelectionController();
        final composer = NgComposerController();

        await tester.pumpWidget(
          _wrap(
            TranscriptSelectionShortcutHost(
              controller: selectionController,
              onAddToChat: (text) =>
                  insertQuotedSelectionIntoComposer(composer, text),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: TranscriptSelectionArea(
                  child: Text(
                    'Assistant explanation paragraph',
                    key: ValueKey('assistant-msg'),
                  ),
                ),
              ),
            ),
          ),
        );

        final rect = tester.getRect(
          find.byKey(const ValueKey('assistant-msg')),
        );
        final target = Offset(rect.left + 24, rect.center.dy);
        await tester.longPressAt(target);
        await tester.pumpAndSettle();

        expect(find.text('Add to chat'), findsOneWidget);
        await tester.tap(find.text('Add to chat'));
        await tester.pumpAndSettle();

        expect(composer.text, startsWith('> '));
        expect(composer.text, contains('Assistant'));
      },
    );

    testWidgets(
      'Cmd+L on macOS and Ctrl+L on Linux send active transcript selection to composer',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final store = ShortcutsStore(prefs);
        final selectionController = TranscriptSelectionController();
        final composer = NgComposerController();
        final composerFocus = FocusNode();
        final hostFocus = FocusNode();
        addTearDown(() {
          composerFocus.dispose();
          hostFocus.dispose();
        });

        Future<void> pumpFor(TargetPlatform platform) async {
          await tester.pumpWidget(
            _wrap(
              TranscriptSelectionShortcutHost(
                controller: selectionController,
                shortcutsStore: store,
                platformOverride: platform,
                onAddToChat: (text) {
                  insertQuotedSelectionIntoComposer(composer, text);
                  composerFocus.requestFocus();
                },
                child: Column(
                  children: [
                    Focus(
                      focusNode: hostFocus,
                      autofocus: true,
                      child: const TranscriptSelectionArea(
                        child: Text('Quoted reply content'),
                      ),
                    ),
                    TextField(controller: composer, focusNode: composerFocus),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
        }

        // macOS Cmd+L sends selection.
        await pumpFor(TargetPlatform.macOS);
        selectionController.updateSelection('reply', 'Quoted reply content');
        hostFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        await tester.pump();

        expect(composer.text, '> Quoted reply content\n\n');
        expect(composerFocus.hasFocus, isTrue);

        // Linux Ctrl+L sends selection.
        composer.clear();
        await pumpFor(TargetPlatform.linux);
        selectionController.updateSelection('reply', 'Second excerpt');
        hostFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        expect(composer.text, '> Second excerpt\n\n');

        // When user remaps Search to Ctrl+L on Linux, transcript shortcut yields.
        composer.clear();
        await store.setChord(
          ShortcutAction.search,
          const KeyChord(key: LogicalKeyboardKey.keyL, ctrl: true),
        );
        selectionController.updateSelection('reply', 'Must not steal');
        hostFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyL);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();

        expect(composer.text, '');
      },
    );

    testWidgets(
      '320px phone at 2.0x text scale renders TranscriptSelectionArea without overflow',
      (tester) async {
        final selectionController = TranscriptSelectionController();
        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 320,
              child: TranscriptSelectionShortcutHost(
                controller: selectionController,
                platformOverride: TargetPlatform.android,
                onAddToChat: (_) {},
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: TranscriptSelectionArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'A response paragraph that wraps nicely on a small phone.',
                        ),
                        TranscriptSelectableText('A user bubble message.'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            size: const Size(320, 568),
            textScale: 2.0,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
