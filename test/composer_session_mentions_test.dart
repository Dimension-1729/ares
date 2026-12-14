import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/inline_refs.dart';
import 'package:hermes_android/core/composer/reference_completion.dart';
import 'package:hermes_android/core/composer/session_mentions.dart';
import 'package:hermes_android/core/models/session.dart';
import 'package:hermes_android/core/services/remote_workspace.dart'
    show BotRosterProfile, BotRosterSession;
import 'package:hermes_android/core/widgets/composer_reference_assist.dart';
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

Session _session(
  String id,
  String title, {
  String preview = '',
  bool isLocalDraft = false,
  String source = 'gui',
  int messageCount = 2,
}) => Session(
  id: id,
  title: title,
  model: 'claude-sonnet',
  source: source,
  messageCount: messageCount,
  isActive: false,
  preview: preview,
  startedAt: 1700000000,
  isLocalDraft: isLocalDraft,
);

void main() {
  group('wire-shape parity for @session: mentions', () {
    // Contract refs:
    // - hermes-agent/apps/desktop/src/app/chat/composer/inline-refs.ts:34-38
    // - hermes-agent/apps/desktop/src/app/chat/composer/rich-editor.ts:138-140
    // - hermes-agent/apps/desktop/src/lib/session-refs.ts:48-77
    // - hermes-agent/tools/session_search_tool.py:1008-1015,1065-1067,1185-1188
    test(
      'serialises current and cross-agent sessions as Desktop @session:`<profile>/<id>`',
      () {
        const current = SessionMentionCandidate(
          id: '20260101_abc123',
          profile: '',
          title: 'Release plan',
        );
        expect(current.wireValue, 'default/20260101_abc123');
        expect(current.serializedRef, '@session:`default/20260101_abc123`');

        const crossAgent = SessionMentionCandidate(
          id: '20260102_def456',
          profile: 'research',
          title: 'Benchmarks',
          agentLabel: 'Researcher',
        );
        expect(crossAgent.wireValue, 'research/20260102_def456');
        expect(crossAgent.serializedRef, '@session:`research/20260102_def456`');

        final parsed = parseSessionRefValue(crossAgent.wireValue);
        expect(parsed.profile, 'research');
        expect(parsed.sessionId, '20260102_def456');
      },
    );

    test(
      'collects current + already-loaded cross-agent sessions, skips drafts and duplicates',
      () {
        const bot = BotRosterProfile(
          name: 'research',
          path: '/profiles/research',
          isDefault: false,
          displayName: 'Researcher',
        );
        const defaultBot = BotRosterProfile(
          name: 'default',
          path: '/profiles/default',
          isDefault: true,
          displayName: 'Hermes',
        );
        final candidates = collectSessionMentionCandidates(
          currentSessions: [
            _session('s1', 'Deploy checklist'),
            _session('draft-1', 'Unsaved', isLocalDraft: true),
            _session('cron-empty', '', source: 'cron', messageCount: 0),
          ],
          currentProfile: null,
          agentSessions: [
            // Duplicate of s1 under default profile -> deduplicated.
            (
              bot: defaultBot,
              session: const BotRosterSession(
                id: 's1',
                title: 'Deploy checklist',
              ),
            ),
            // Cross-agent session from profiles.list(include_sessions: true).
            (
              bot: bot,
              session: const BotRosterSession(
                id: 'r1',
                title: 'Architecture notes',
              ),
            ),
          ],
        );

        expect(candidates.map((c) => c.wireValue).toList(), [
          'default/s1',
          'research/r1',
        ]);
        expect(candidates[0].agentLabel, isNull);
        expect(candidates[1].agentLabel, 'Researcher');
      },
    );

    test(
      'filters by title (prefix ahead of substring), excludes active chat, resolves label',
      () {
        const all = [
          SessionMentionCandidate(
            id: 'cur',
            profile: 'default',
            title: 'Current chat',
          ),
          SessionMentionCandidate(
            id: 's1',
            profile: 'default',
            title: 'Weekly deploy retrospective',
          ),
          SessionMentionCandidate(
            id: 's2',
            profile: 'default',
            title: 'Deploy checklist',
          ),
          SessionMentionCandidate(
            id: 'r1',
            profile: 'ops',
            title: 'Incident timeline',
            agentLabel: 'Ops',
          ),
        ];

        final hits = filterSessionMentions(
          all,
          'deploy',
          excludeSessionId: 'cur',
          excludeProfile: 'default',
        );
        expect(hits.map((c) => c.id).toList(), ['s2', 's1']);

        final byAgent = filterSessionMentions(
          all,
          'ops',
          excludeSessionId: 'cur',
          excludeProfile: 'default',
        );
        expect(byAgent.map((c) => c.id).toList(), ['r1']);

        expect(
          resolveSessionMentionLabel('default/s2', all),
          'Deploy checklist',
        );
        expect(resolveSessionMentionLabel('ops/r1', all), 'Incident timeline');
        expect(resolveSessionMentionLabel('default/unknown', all), isNull);
      },
    );
  });

  group('@session: composer menu & chip integration', () {
    final candidates = const [
      SessionMentionCandidate(
        id: 'cur',
        profile: 'default',
        title: 'Current chat',
      ),
      SessionMentionCandidate(
        id: '20260101_deploy99',
        profile: 'default',
        title: 'Deploy checklist',
      ),
      SessionMentionCandidate(
        id: '20260102_arch77',
        profile: 'research',
        title: 'Architecture notes',
        agentLabel: 'Researcher',
      ),
    ];

    testWidgets(
      'choosing @session: from menu lists chats, searches by title and inserts titled chip',
      (tester) async {
        var completePathCalls = 0;
        final controller = NgComposerController(
          text: '@',
          sessionLabelResolver: (v) =>
              resolveSessionMentionLabel(v, candidates),
        );
        controller.selection = const TextSelection.collapsed(offset: 1);

        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                ComposerReferenceAssist(
                  controller: controller,
                  inlineChipsInEditor: true,
                  debounce: Duration.zero,
                  sessionMentions: () => candidates,
                  activeSessionId: 'cur',
                  activeSessionProfile: 'default',
                  completePath: (query) async {
                    completePathCalls++;
                    return const [
                      ReferenceSuggestion(
                        insert: '@file:',
                        label: '@file:',
                        meta: 'attach file',
                        kind: 'file',
                      ),
                    ];
                  },
                ),
                TextField(controller: controller),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        // @session: starter appears alongside gateway rows.
        expect(find.text('@session:'), findsOneWidget);
        await tester.tap(find.text('@session:'));
        await tester.pump();

        // Choosing @session: leaves caret after ':' and lists chats without calling complete.path.
        expect(controller.text, '@session:');
        final callsBeforeSearch = completePathCalls;
        expect(find.text('Deploy checklist'), findsOneWidget);
        expect(find.text('Architecture notes'), findsOneWidget);
        expect(find.text('Current chat'), findsNothing);

        // Type a title query to narrow the list.
        controller.value = const TextEditingValue(
          text: '@session:arch',
          selection: TextSelection.collapsed(offset: 13),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        expect(completePathCalls, callsBeforeSearch);
        expect(find.text('Architecture notes'), findsOneWidget);
        expect(find.text('Deploy checklist'), findsNothing);

        // Pick the cross-agent chat -> inserts Desktop wire form and renders titled inline chip.
        await tester.tap(find.text('Architecture notes'));
        await tester.pump();

        expect(controller.text, '@session:`research/20260102_arch77` ');
        expect(find.byType(NgInlineRefChip), findsOneWidget);
        expect(find.text('Architecture notes'), findsOneWidget);
      },
    );

    testWidgets('shows quiet empty state when no chats match', (tester) async {
      final controller = NgComposerController(text: '@session:zzzz');
      controller.selection = const TextSelection.collapsed(offset: 13);

      await tester.pumpWidget(
        _wrap(
          ComposerReferenceAssist(
            controller: controller,
            inlineChipsInEditor: true,
            debounce: Duration.zero,
            sessionMentions: () => candidates,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('No matching chats'), findsOneWidget);
    });

    testWidgets(
      'older gateway without sessionAuthority hides @session: with no error noise',
      (tester) async {
        final controller = NgComposerController(text: '@');
        controller.selection = const TextSelection.collapsed(offset: 1);

        await tester.pumpWidget(
          _wrap(
            ComposerReferenceAssist(
              controller: controller,
              inlineChipsInEditor: true,
              debounce: Duration.zero,
              // Null sessionMentions mirrors chat.gateway.sessionAuthority == false.
              sessionMentions: null,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('@session:'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320px phone at 2.0x text scale renders @session: menu without overflow',
      (tester) async {
        final controller = NgComposerController(text: '@session:');
        controller.selection = const TextSelection.collapsed(offset: 9);

        await tester.pumpWidget(
          _wrap(
            SizedBox(
              width: 320,
              child: SingleChildScrollView(
                child: ComposerReferenceAssist(
                  controller: controller,
                  inlineChipsInEditor: true,
                  debounce: Duration.zero,
                  sessionMentions: () => candidates,
                  activeSessionId: 'cur',
                ),
              ),
            ),
            size: const Size(320, 568),
            textScale: 2.0,
          ),
        );
        await tester.pump();

        expect(find.text('Deploy checklist'), findsOneWidget);
        expect(find.text('Architecture notes'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
