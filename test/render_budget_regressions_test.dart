import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/artifact_library.dart';
import 'package:hermes_android/core/render/plugin_slots.dart';
import 'package:hermes_android/core/render/rich_blocks.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/verbose_mode_preference.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/utils/media_tags.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/transcript_selection_to_composer.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedConnection _connection(String id) => SavedConnection(
  id: id,
  label: 'Home $id',
  host: '198.51.100.5',
  port: 9119,
  apiKey: 'k',
  desktopGatewayUrl: 'http://198.51.100.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

String _base64(int length) =>
    List.generate(length, (i) => 'ABCDEFGHabcdefgh0123+/'[i % 22]).join();

Future<void> _pumpNg(
  WidgetTester tester,
  NextGenGateway gateway,
  NgChatController chat,
) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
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
        child: Scaffold(
          body: NgChatView(
            key: ObjectKey(chat),
            chat: chat,
            onOpenSidebar: () {},
            onNewChat: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'verbose_mode': true});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    resetSandboxedRenderer();
  });
  tearDown(resetSandboxedRenderer);

  group('NextGen scoped rebuild regressions', () {
    testWidgets(
      'streaming text deltas rebuild only the active reply, not NgChatView',
      (tester) async {
        final gateway = NextGenGateway(_connection('c1'));
        addTearDown(gateway.dispose);
        final chat = NgChatController(gateway, sessionId: 's')
          ..runtimeId = 'rt-s';
        chat.debugApplyHistory([
          {'role': 'user', 'content': 'go'},
        ]);
        addTearDown(chat.dispose);
        await _pumpNg(tester, gateway, chat);

        gateway.debugEmit(
          StreamEvent(type: 'message.start', data: const {}, sessionId: 'rt-s'),
        );
        gateway.debugEmit(
          StreamEvent(
            type: 'message.delta',
            data: {'text': 'Result:\n\n::x{${'a' * 4000}}\n\nThen '},
            sessionId: 'rt-s',
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));

        final rebuilt = <String, int>{};
        debugOnRebuildDirtyWidget = (element, _) {
          final name = element.widget.runtimeType.toString();
          rebuilt[name] = (rebuilt[name] ?? 0) + 1;
        };
        addTearDown(() => debugOnRebuildDirtyWidget = null);

        for (var i = 0; i < 4; i++) {
          rebuilt.clear();
          gateway.debugEmit(
            StreamEvent(
              type: 'message.delta',
              data: {'text': 'word$i '},
              sessionId: 'rt-s',
            ),
          );
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            rebuilt['NgChatView'] ?? 0,
            0,
            reason: 'delta $i must not rebuild the full NgChatView shell',
          );
          expect(rebuilt['_AssistantBlock'] ?? 0, 1);
          if (i >= 1) {
            final total = rebuilt.values.fold<int>(0, (a, b) => a + b);
            expect(
              total,
              lessThan(60),
              reason: 'steady delta $i rebuilt $total',
            );
          }
        }

        expect(find.textContaining('word0 word1 word2 word3'), findsOneWidget);
        // Completion still triggers a full update so terminal actions appear.
        rebuilt.clear();
        gateway.debugEmit(
          StreamEvent(
            type: 'message.complete',
            data: const {'status': 'complete'},
            sessionId: 'rt-s',
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(rebuilt['NgChatView'] ?? 0, greaterThan(0));
        expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'expanding a vision tool row scopes rebuilds, avoids EditableText, and preserves image + selection',
      (tester) async {
        await VerboseModePreferenceStore.setEnabled(false);
        final gateway = NextGenGateway(_connection('c1'));
        addTearDown(gateway.dispose);
        final args = jsonEncode({
          'image_url': 'data:image/png;base64,${_base64(6000)}',
          'question': 'what is it',
        });
        final chat = NgChatController(gateway, sessionId: 's')
          ..runtimeId = 'rt-s';
        chat.debugApplyHistory([
          {'role': 'user', 'content': 'look'},
          {
            'role': 'assistant',
            'content': '',
            'id': 'a1',
            'tool_calls': [
              {
                'id': 't-1',
                'function': {'name': 'vision_analyze', 'arguments': args},
              },
            ],
          },
          {
            'role': 'tool',
            'tool_call_id': 't-1',
            'content': 'A cat. Screenshot path: /tmp/cat.png',
          },
          {'role': 'assistant', 'content': 'It is a cat.'},
        ]);
        addTearDown(chat.dispose);
        await _pumpNg(tester, gateway, chat);

        await tester.ensureVisible(find.text('Used vision_analyze'));
        await tester.pump();
        await tester.tap(find.text('Used vision_analyze'));
        await tester.pump();
        await tester.ensureVisible(find.text('vision_analyze'));
        await tester.pump();

        final rebuilt = <String, int>{};
        // Rebuilds of widgets that were already built. Since 5.4.0 the
        // tapped row stays in view when it expands, so the user bubble above
        // it can be built for the first time here; that is not a rebuild.
        final rebuiltExisting = <String, int>{};
        debugOnRebuildDirtyWidget = (element, builtOnce) {
          final name = element.widget.runtimeType.toString();
          rebuilt[name] = (rebuilt[name] ?? 0) + 1;
          if (builtOnce) {
            rebuiltExisting[name] = (rebuiltExisting[name] ?? 0) + 1;
          }
        };
        addTearDown(() => debugOnRebuildDirtyWidget = null);

        rebuilt.clear();
        rebuiltExisting.clear();
        await tester.tap(find.text('vision_analyze'));
        await tester.pump();
        await tester.pump();

        expect(rebuilt['NgChatView'] ?? 0, 0);
        expect(rebuilt['_AssistantBlock'] ?? 0, 0);
        expect(rebuilt['_Disclosure'] ?? 0, 0);
        expect(rebuilt['TranscriptSelectionArea'] ?? 0, 0);
        expect(rebuiltExisting['SelectableText'] ?? 0, 0);
        expect(rebuiltExisting['EditableText'] ?? 0, 0);
        expect(
          rebuiltExisting.values.fold<int>(0, (a, b) => a + b),
          lessThan(120),
        );

        expect(
          find.byKey(const Key('inspected-image-cat.png')),
          findsOneWidget,
        );
        expect(find.text('cat.png'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(TranscriptSelectionArea),
            matching: find.text('${args.substring(0, 4000)}…'),
          ),
          findsOneWidget,
        );
        final resultText = find.descendant(
          of: find.byType(TranscriptSelectionArea),
          matching: find.text('A cat. Screenshot path: /tmp/cat.png'),
        );
        // The header repeats a short preview, but is explicitly excluded from
        // selection. Only the full result must participate in transcript copy.
        final selectableResults = resultText.evaluate().where((element) {
          var selectable = false;
          element.visitAncestorElements((ancestor) {
            final container = ancestor.widget;
            if (container is SelectionContainer) {
              selectable = container.delegate != null;
              return false;
            }
            return true;
          });
          return selectable;
        });
        expect(resultText, findsNWidgets(2));
        expect(selectableResults, hasLength(1));

        // Switching to a second chat isolates expansion state cleanly.
        final chat2 = NgChatController(gateway, sessionId: 's2')
          ..runtimeId = 'rt-s2';
        chat2.debugApplyHistory([
          {'role': 'user', 'content': 'look again'},
          {
            'role': 'assistant',
            'content': '',
            'id': 'a1',
            'tool_calls': [
              {
                'id': 't-1',
                'function': {'name': 'vision_analyze', 'arguments': '{}'},
              },
            ],
          },
          {
            'role': 'tool',
            'tool_call_id': 't-1',
            'content': 'Screenshot path: /tmp/dog.png',
          },
          {'role': 'assistant', 'content': 'It is a dog.'},
        ]);
        addTearDown(chat2.dispose);
        await _pumpNg(tester, gateway, chat2);
        expect(find.text('dog.png'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('Artifact index and prose scanner fidelity', () {
    test('over-cap URLs and paths are skipped while in-cap neighbours index', () {
      const urlPrefix = 'https://example.org/';
      final exactUrl =
          '$urlPrefix${'a' * (indexedValueMaxChars - urlPrefix.length)}';
      final overUrl = '${exactUrl}x';
      const pathPrefix = '/tmp/';
      const pathSuffix = '.png';
      final exactPath =
          '$pathPrefix${'b' * (indexedValueMaxChars - pathPrefix.length - pathSuffix.length)}$pathSuffix';
      final overPath = '/tmp/${'c' * indexedValueMaxChars}.png';

      final found = indexArtifactsFromMessages(
        sessionId: 's',
        sessionTitle: 't',
        messages: [
          {
            'role': 'assistant',
            'content':
                '$overUrl $exactUrl $overPath $exactPath https://ok.example/r.pdf /tmp/shot.png',
            'timestamp': 1,
          },
        ],
      ).map((item) => item.value).toSet();

      expect(found, contains(exactUrl));
      expect(found, contains(exactPath));
      expect(found, contains('https://ok.example/r.pdf'));
      expect(found, contains('/tmp/shot.png'));
      expect(found, isNot(contains(overUrl)));
      expect(found, isNot(contains(overPath)));
    });

    test('MEDIA prefix pre-check preserves case-insensitive extraction', () {
      expect(extractMediaTagRefs('no media here: http://x.org/a.png'), isEmpty);
      expect(extractMediaTagRefs('short'), isEmpty);
      expect(
        extractMediaTagRefs(
          'media:/tmp/lower.png and MeDiA:/tmp/mixed.pdf',
        ).map((ref) => ref.path).toList(),
        ['/tmp/lower.png', '/tmp/mixed.pdf'],
      );
    });

    test('rich prose and code fence fast paths preserve all rich blocks', () {
      const plain = 'Just plain prose with no fences, alerts, or tables.';
      expect(ngSplitCodeFences(''), isEmpty);
      expect(ngSplitCodeFences(plain), [(plain, false)]);
      expect(ngSplitCodeFences('before\n```dart\nvoid main() {}\n```\nafter'), [
        ('before\n', false),
        ('```dart\nvoid main() {}\n```\n', true),
        ('after', false),
      ]);

      final plainPieces = splitRichProse(plain);
      expect(plainPieces, hasLength(1));
      expect((plainPieces.single as ProsePiece).text, plain);

      final richPieces = splitRichProse(
        '> [!NOTE]\n> Hello\n\n| a | b |\n|---|---|\n| 1 | 2 |',
      );
      expect(
        richPieces
            .whereType<RichPiece>()
            .map((p) => p.value.runtimeType)
            .toList(),
        [AlertPiece, TablePiece],
      );
    });
  });
}
