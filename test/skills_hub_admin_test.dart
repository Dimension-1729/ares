import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/capability_pages.dart';
import 'package:hermes_android/core/widgets/markdown_file_preview.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

// Wire fixtures copied from Hermes Agent v1.0.0:
// - GET /api/skills/hub/updates: hermes_cli/web_routers/skills.py:127-144
// - GET /api/skills/hub/official: hermes_cli/web_routers/skills.py:147-168
// - GET /api/skills/hub/sources: hermes_cli/web_routers/skills.py:171-206
// - GET /api/skills/hub/search: hermes_cli/web_routers/skills.py:209-239
// - GET /api/skills/hub/preview: hermes_cli/web_routers/skills.py:251-286
// - POST /api/skills: hermes_cli/web_routers/skills.py:480-492,
//   SkillCreate in hermes_cli/web_models.py:559-563,
//   _create_skill and validators in tools/skill_manager_tool.py:106-192,471-509

const _installedSkillsFixture = [
  {
    'name': 'pdf-tools',
    'description': 'Extract text from PDFs',
    'enabled': true,
    'locked': false,
    'provenance': 'hub',
  },
];

const _officialFixture = {
  'skills': [
    {
      'name': 'pdf-tools',
      'description': 'Extract text from PDFs',
      'source': 'official',
      'identifier': 'official/documents/pdf-tools',
      'trust_level': 'builtin',
      'repo': null,
      'tags': ['pdf', 'documents'],
      'category': 'documents',
      'installed': true,
    },
    {
      'name': 'git-review',
      'description': 'Review local git diffs',
      'source': 'official',
      'identifier': 'official/dev/git-review',
      'trust_level': 'builtin',
      'repo': null,
      'tags': ['git'],
      'category': 'dev',
      'installed': false,
    },
  ],
};

const _sourcesFixture = {
  'sources': [
    {'id': 'official', 'label': 'Official catalog', 'searchable': true},
    {
      'id': 'hermes-index',
      'label': 'Hermes Index',
      'available': true,
      'searchable': true,
    },
    {
      'id': 'github',
      'label': 'GitHub',
      'rate_limited': true,
      'searchable': false,
    },
  ],
  'index_available': true,
  'featured': [
    {
      'name': 'web-research',
      'description': 'Structured web research workflow',
      'source': 'hermes-index',
      'identifier': 'nous/skills/web-research',
      'trust_level': 'trusted',
      'repo': 'nous/skills',
      'tags': ['web'],
    },
  ],
  'installed': {
    'official/documents/pdf-tools': {
      'name': 'pdf-tools',
      'trust_level': 'builtin',
      'scan_verdict': 'safe',
    },
  },
};

const _searchFixture = {
  'results': [
    {
      'name': 'csv-clean',
      'description': 'Clean and normalise CSV files',
      'source': 'hermes-index',
      'identifier': 'community/data/csv-clean',
      'trust_level': 'community',
      'repo': 'community/data',
      'tags': ['csv'],
    },
  ],
  'source_counts': {'hermes-index': 1},
  'timed_out': ['clawhub'],
  'installed': <String, Object?>{},
};

const _previewFixture = {
  'name': 'git-review',
  'description': 'Review local git diffs',
  'source': 'official',
  'identifier': 'official/dev/git-review',
  'trust_level': 'builtin',
  'repo': null,
  'tags': ['git'],
  'skill_md':
      '# Git Review\n\n'
      'Inspect changes before merging.\n\n'
      '![remote tracker](https://untrusted.example/pixel.png)\n',
  'files': ['SKILL.md', 'scripts/diff.py'],
};

const _updatesFixture = {
  'updates': [
    {
      'name': 'pdf-tools',
      'identifier': 'official/documents/pdf-tools',
      'source': 'official',
    },
  ],
};

void main() {
  group('Skills Hub wire contracts', () {
    test(
      'official, sources, search, preview and updates pin exact routes and parsing',
      () async {
        // Contract: hermes_cli/web_routers/skills.py:127-286
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query]);
            return switch (path) {
              'skills/hub/official' => CapabilityResponse(
                200,
                jsonEncode(_officialFixture),
              ),
              'skills/hub/sources' => CapabilityResponse(
                200,
                jsonEncode(_sourcesFixture),
              ),
              'skills/hub/search' => CapabilityResponse(
                200,
                jsonEncode(_searchFixture),
              ),
              'skills/hub/preview' => CapabilityResponse(
                200,
                jsonEncode(_previewFixture),
              ),
              'skills/hub/updates' => CapabilityResponse(
                200,
                jsonEncode(_updatesFixture),
              ),
              _ => const CapabilityResponse(500, '{}'),
            };
          },
        );

        final official = await admin.officialHubSkills();
        expect(official, hasLength(2));
        expect(official[0].identifier, 'official/documents/pdf-tools');
        expect(official[0].category, 'documents');
        expect(official[0].installed, isTrue);
        expect(official[1].installed, isFalse);

        final sources = await admin.skillHubSources();
        expect(sources.indexAvailable, isTrue);
        expect(sources.sources, hasLength(3));
        expect(sources.sources[2].rateLimited, isTrue);
        expect(sources.featured.single.identifier, 'nous/skills/web-research');
        expect(sources.installedIdentifiers, {'official/documents/pdf-tools'});

        final emptySearch = await admin.searchSkillsHub('   ');
        expect(emptySearch.results, isEmpty);

        final search = await admin.searchSkillsHub(
          'csv',
          source: 'hermes-index',
          limit: 15,
        );
        expect(search.results.single.name, 'csv-clean');
        expect(search.sourceCounts, {'hermes-index': 1});
        expect(search.timedOut, ['clawhub']);

        final preview = await admin.previewHubSkill('official/dev/git-review');
        expect(preview.name, 'git-review');
        expect(preview.files, ['SKILL.md', 'scripts/diff.py']);
        expect(preview.skillMd, contains('# Git Review'));

        final updates = await admin.skillHubUpdates();
        expect(updates.single.name, 'pdf-tools');
        expect(updates.single.identifier, 'official/documents/pdf-tools');
        expect(updates.single.source, 'official');

        expect(calls, [
          [
            'GET',
            'skills/hub/official',
            {'profile': 'work'},
          ],
          [
            'GET',
            'skills/hub/sources',
            {'profile': 'work'},
          ],
          [
            'GET',
            'skills/hub/search',
            {
              'q': 'csv',
              'source': 'hermes-index',
              'limit': '15',
              'profile': 'work',
            },
          ],
          [
            'GET',
            'skills/hub/preview',
            {'identifier': 'official/dev/git-review', 'profile': 'work'},
          ],
          [
            'GET',
            'skills/hub/updates',
            {'profile': 'work'},
          ],
        ]);
      },
    );

    test(
      'POST /api/skills pins SkillCreate body, YAML frontmatter and optional category',
      () async {
        // Contract: hermes_cli/web_routers/skills.py:480-492,
        // SkillCreate in hermes_cli/web_models.py:559-563,
        // _create_skill in tools/skill_manager_tool.py:471-509
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query, body]);
            final req = body! as Map;
            return CapabilityResponse(
              200,
              jsonEncode({
                'success': true,
                'message': "Skill '${req['name']}' created.",
                'path': req['category'] != null
                    ? '${req['category']}/${req['name']}'
                    : '${req['name']}',
                'skill_md': '/tmp/skills/${req['name']}/SKILL.md',
                if (req['category'] != null) 'category': req['category'],
              }),
            );
          },
        );

        final withCategory = await admin.createSkill(
          name: 'release-check',
          category: 'devops',
          description: 'Run checks: lint & test.',
          body: '# Release Check\n\n1. Run tests.',
        );
        expect(withCategory.name, 'release-check');
        expect(withCategory.path, 'devops/release-check');
        expect(withCategory.category, 'devops');

        final withoutCategory = await admin.createSkill(
          name: 'quick-note',
          description: 'Capture quick notes.',
          body: 'Write notes cleanly.',
        );
        expect(withoutCategory.name, 'quick-note');
        expect(withoutCategory.category, isNull);

        expect(calls, [
          [
            'POST',
            'skills',
            {'profile': 'work'},
            {
              'name': 'release-check',
              'content':
                  '---\nname: release-check\ndescription: "Run checks: lint & test."\n---\n\n# Release Check\n\n1. Run tests.\n',
              'category': 'devops',
            },
          ],
          [
            'POST',
            'skills',
            {'profile': 'work'},
            {
              'name': 'quick-note',
              'content':
                  '---\nname: quick-note\ndescription: "Capture quick notes."\n---\n\nWrite notes cleanly.\n',
            },
          ],
        ]);
      },
    );

    test(
      'skill authoring validation matches server rules and routes refusals to fields',
      () async {
        // Contract: tools/skill_manager_tool.py:106-192,471-498
        var sent = false;
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            sent = true;
            return const CapabilityResponse(200, '{"success":true}');
          },
        );

        expect(validateSkillName(''), CapabilityFailure.skillNameRequired);
        expect(validateSkillName('a' * 65), CapabilityFailure.skillNameTooLong);
        expect(
          validateSkillName('BadName'),
          CapabilityFailure.skillNameInvalid,
        );
        expect(
          validateSkillName('-leading-hyphen'),
          CapabilityFailure.skillNameInvalid,
        );
        expect(
          validateSkillName('../escape'),
          CapabilityFailure.skillNameInvalid,
        );
        expect(validateSkillName('my-skill.v1_2'), isNull);

        expect(validateSkillCategory(''), isNull);
        expect(validateSkillCategory(null), isNull);
        expect(
          validateSkillCategory('a/b'),
          CapabilityFailure.skillCategoryInvalid,
        );
        expect(
          validateSkillCategory('a' * 65),
          CapabilityFailure.skillCategoryTooLong,
        );
        expect(validateSkillCategory('devops'), isNull);

        expect(
          validateSkillDescription('   '),
          CapabilityFailure.skillDescriptionRequired,
        );
        expect(
          validateSkillDescription('x' * 1025),
          CapabilityFailure.skillDescriptionTooLong,
        );
        expect(validateSkillDescription('Valid trigger.'), isNull);

        final huge = 'x' * 100001;
        expect(
          validateSkillBody('', builtContent: '---\n---\n'),
          CapabilityFailure.skillBodyRequired,
        );
        expect(
          validateSkillBody(huge, builtContent: huge),
          CapabilityFailure.skillContentTooLong,
        );

        await expectLater(
          admin.createSkill(
            name: 'Invalid_Name',
            description: 'Valid.',
            body: 'Body.',
          ),
          throwsA(
            isA<CapabilityException>().having(
              (e) => e.reason,
              'reason',
              CapabilityFailure.skillNameInvalid,
            ),
          ),
        );
        expect(sent, isFalse);

        // Server refusal classification matches exact messages from _create_skill.
        expect(
          classifySkillServerError(
            "A skill named 'pdf-tools' already exists at /home/user/.hermes/skills/pdf-tools.",
          ),
          SkillFormField.name,
        );
        expect(
          classifySkillServerError(
            "Invalid category 'bad/cat'. Categories must be a single directory name.",
          ),
          SkillFormField.category,
        );
        expect(
          classifySkillServerError(
            'Description is 84 chars; a skill description must fit the 60-char skill index.',
          ),
          SkillFormField.description,
        );
        expect(
          classifySkillServerError(
            'SKILL.md must have content after the frontmatter.',
          ),
          SkillFormField.body,
        );
        expect(
          classifySkillServerError(
            'Security scan blocked this skill (dangerous findings).',
          ),
          SkillFormField.general,
        );
      },
    );
  });

  group('Skills Hub UI', () {
    Widget wrap(CapabilityAdmin admin) {
      return MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: CapabilityAdminScreen(admin: admin),
      );
    }

    testWidgets(
      'browse official, preview SKILL.md without network images, and scan before install',
      (tester) async {
        final calls = <String>[];
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            calls.add('$method $path');
            return switch (path) {
              'skills' => CapabilityResponse(
                200,
                jsonEncode(_installedSkillsFixture),
              ),
              'skills/hub/official' => CapabilityResponse(
                200,
                jsonEncode(_officialFixture),
              ),
              'skills/hub/sources' => CapabilityResponse(
                200,
                jsonEncode(_sourcesFixture),
              ),
              'skills/hub/preview' => CapabilityResponse(
                200,
                jsonEncode(_previewFixture),
              ),
              'skills/hub/scan' => const CapabilityResponse(
                200,
                '{"verdict":"safe","policy":"allow","findings":[]}',
              ),
              'skills/hub/install' => const CapabilityResponse(
                200,
                '{"ok":true,"installed":true}',
              ),
              _ => const CapabilityResponse(200, '{}'),
            };
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();

        // Official catalogue renders with git-review ready to preview/install.
        final previewBtn = find.byKey(
          const Key('hub-preview-official/dev/git-review'),
        );
        await tester.scrollUntilVisible(
          previewBtn,
          150,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(previewBtn);
        await tester.pumpAndSettle();

        // Preview renders manifest files + MarkdownFilePreview with ZERO Image widgets.
        expect(find.byKey(const Key('hub-preview-files')), findsOneWidget);
        expect(find.text('scripts/diff.py'), findsOneWidget);
        expect(find.byType(MarkdownFilePreview), findsOneWidget);
        expect(find.text('remote tracker'), findsOneWidget);
        expect(find.byType(Image), findsNothing);

        // Installing from preview scans first, then installs.
        await tester.tap(find.byKey(const Key('hub-preview-install')));
        await tester.pumpAndSettle();

        final scanIndex = calls.indexOf('GET skills/hub/scan');
        final installIndex = calls.indexOf('POST skills/hub/install');
        expect(scanIndex, greaterThanOrEqualTo(0));
        expect(installIndex, greaterThan(scanIndex));
      },
    );

    testWidgets(
      'search hub sources shows featured, source filter, timeout notice and results',
      (tester) async {
        final queries = <Map<String, String>?>[];
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills/hub/search') {
              queries.add(query);
              return CapabilityResponse(200, jsonEncode(_searchFixture));
            }
            return switch (path) {
              'skills' => CapabilityResponse(
                200,
                jsonEncode(_installedSkillsFixture),
              ),
              'skills/hub/official' => CapabilityResponse(
                200,
                jsonEncode(_officialFixture),
              ),
              'skills/hub/sources' => CapabilityResponse(
                200,
                jsonEncode(_sourcesFixture),
              ),
              _ => const CapabilityResponse(200, '{}'),
            };
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();

        final searchTab = find.byKey(const Key('hub-tab-search'));
        await tester.scrollUntilVisible(
          searchTab,
          150,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(searchTab);
        await tester.pumpAndSettle();

        // Featured skill shown before searching.
        expect(find.text('web-research'), findsOneWidget);

        // Select source and search.
        final sourcePicker = find.byKey(
          const ValueKey('hub-source-filter-all'),
        );
        await tester.ensureVisible(sourcePicker);
        await tester.tap(sourcePicker);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hermes Index').last);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('hub-search-query')),
          'csv',
        );
        await tester.tap(find.byKey(const Key('hub-search-submit')));
        await tester.pumpAndSettle();

        expect(queries.single?['q'], 'csv');
        expect(queries.single?['source'], 'hermes-index');
        expect(find.byKey(const Key('hub-search-timeout')), findsOneWidget);
        expect(find.text('csv-clean'), findsOneWidget);
      },
    );

    testWidgets(
      'check for updates shows available updates and uninstall confirms',
      (tester) async {
        final uninstalls = <Object?>[];
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills/hub/uninstall') {
              uninstalls.add(body);
              return const CapabilityResponse(200, '{"ok":true}');
            }
            return switch (path) {
              'skills' => CapabilityResponse(
                200,
                jsonEncode(_installedSkillsFixture),
              ),
              'skills/hub/official' => CapabilityResponse(
                200,
                jsonEncode(_officialFixture),
              ),
              'skills/hub/sources' => CapabilityResponse(
                200,
                jsonEncode(_sourcesFixture),
              ),
              'skills/hub/updates' => CapabilityResponse(
                200,
                jsonEncode(_updatesFixture),
              ),
              _ => const CapabilityResponse(200, '{}'),
            };
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('skill-check-updates')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('hub-updates-list')), findsOneWidget);
        expect(find.text('Update available'), findsOneWidget);

        // Uninstall hub skill requires confirmation.
        await tester.tap(find.byKey(const Key('skill-uninstall-pdf-tools')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(uninstalls, isEmpty);

        await tester.tap(find.byKey(const Key('skill-uninstall-pdf-tools')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-uninstall-skill')));
        await tester.pumpAndSettle();
        expect(uninstalls, [
          {'name': 'pdf-tools'},
        ]);
      },
    );

    testWidgets(
      'older gateway 404 hides hub browse, search, preview and update check silently',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') {
              return CapabilityResponse(
                200,
                jsonEncode(_installedSkillsFixture),
              );
            }
            if (path.startsWith('skills/hub/')) {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();

        // Official and sources 404s hide hub section silently.
        expect(find.byKey(const Key('hub-tab-official')), findsNothing);
        expect(find.byKey(const Key('hub-tab-search')), findsNothing);
        expect(find.byKey(const Key('capability-error')), findsNothing);
        // Installed skill still shown.
        expect(find.text('pdf-tools'), findsOneWidget);

        // Check for updates 404 hides update button silently.
        await tester.tap(find.byKey(const Key('skill-check-updates')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('skill-check-updates')), findsNothing);
        expect(find.byKey(const Key('capability-error')), findsNothing);

        // Preview 404 hides preview button silently.
        await tester.enterText(
          find.byKey(const Key('hub-identifier')),
          'official/dev/git-review',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('hub-identifier-preview')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('hub-identifier-preview')), findsNothing);
        expect(find.byKey(const Key('capability-error')), findsNothing);
      },
    );

    testWidgets('fits 320px phone at 2.0x text scale without overflow', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async {
          return switch (path) {
            'skills' => CapabilityResponse(
              200,
              jsonEncode(_installedSkillsFixture),
            ),
            'skills/hub/official' => CapabilityResponse(
              200,
              jsonEncode(_officialFixture),
            ),
            'skills/hub/sources' => CapabilityResponse(
              200,
              jsonEncode(_sourcesFixture),
            ),
            _ => const CapabilityResponse(200, '{}'),
          };
        },
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: wrap(admin),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('hub-preview-official/dev/git-review')),
        120,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'New skill validates locally, routes server refusals to fields, creates and refreshes list',
      (tester) async {
        final skills = List<Map<String, Object?>>.from(
          _installedSkillsFixture.map((e) => Map<String, Object?>.from(e)),
        );
        final posts = <Object?>[];
        var nextError = '';

        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'skills') {
              return CapabilityResponse(200, jsonEncode(skills));
            }
            if (method == 'POST' && path == 'skills') {
              posts.add(body);
              if (nextError.isNotEmpty) {
                final detail = nextError;
                nextError = '';
                return CapabilityResponse(400, jsonEncode({'detail': detail}));
              }
              final req = body! as Map;
              skills.add({
                'name': '${req['name']}',
                'description': 'Run release checks.',
                'enabled': true,
                'locked': false,
                'provenance': 'agent',
              });
              return CapabilityResponse(
                200,
                jsonEncode({
                  'success': true,
                  'message': "Skill '${req['name']}' created.",
                  'path': '${req['name']}',
                }),
              );
            }
            if (path.startsWith('skills/hub/')) {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('skill-create-open')));
        await tester.pumpAndSettle();

        // Body starts empty (no pre-filled template, matching Desktop).
        final bodyField = tester.widget<TextField>(
          find.byKey(const Key('skill-create-body')),
        );
        expect(bodyField.controller!.text, isEmpty);

        // Submitting empty form shows device-side field errors and sends nothing.
        await tester.tap(find.byKey(const Key('skill-create-submit')));
        await tester.pumpAndSettle();
        expect(posts, isEmpty);
        expect(find.text('Skill name is required.'), findsOneWidget);
        expect(find.text('Description is required.'), findsOneWidget);
        expect(find.text('Skill instructions are required.'), findsOneWidget);

        // Invalid name & category are caught on-device without hitting server.
        await tester.enterText(
          find.byKey(const Key('skill-create-name')),
          'Bad Name!',
        );
        await tester.enterText(
          find.byKey(const Key('skill-create-category')),
          'nested/cat',
        );
        await tester.enterText(
          find.byKey(const Key('skill-create-description')),
          'Run release checks.',
        );
        await tester.enterText(
          find.byKey(const Key('skill-create-body')),
          '# Steps\n\n1. Run flutter test.',
        );
        await tester.tap(find.byKey(const Key('skill-create-submit')));
        await tester.pumpAndSettle();
        expect(posts, isEmpty);
        final nameInput = tester.widget<TextField>(
          find.byKey(const Key('skill-create-name')),
        );
        final catInput = tester.widget<TextField>(
          find.byKey(const Key('skill-create-category')),
        );
        expect(nameInput.decoration!.errorText, isNotNull);
        expect(catInput.decoration!.errorText, isNotNull);

        // Duplicate-name refusal from server is attached to the Name field.
        nextError =
            "A skill named 'pdf-tools' already exists at /home/u/.hermes/skills/pdf-tools.";
        await tester.enterText(
          find.byKey(const Key('skill-create-name')),
          'pdf-tools',
        );
        await tester.enterText(
          find.byKey(const Key('skill-create-category')),
          'devops',
        );
        await tester.tap(find.byKey(const Key('skill-create-submit')));
        await tester.pumpAndSettle();
        expect(posts, hasLength(1));
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('skill-create-name')))
              .decoration!
              .errorText,
          contains("A skill named 'pdf-tools' already exists"),
        );

        // Description-budget refusal from server is attached to the Description field.
        nextError =
            'Description is 84 chars; a skill description must fit the 60-char skill index.';
        await tester.enterText(
          find.byKey(const Key('skill-create-name')),
          'release-check',
        );
        await tester.tap(find.byKey(const Key('skill-create-submit')));
        await tester.pumpAndSettle();
        expect(posts, hasLength(2));
        expect(
          tester
              .widget<TextField>(
                find.byKey(const Key('skill-create-description')),
              )
              .decoration!
              .errorText,
          contains('60-char skill index'),
        );

        // Successful creation sends POST /api/skills, closes page and refreshes list.
        await tester.tap(find.byKey(const Key('skill-create-submit')));
        await tester.pumpAndSettle();
        expect(posts, hasLength(3));
        expect(find.text('release-check'), findsOneWidget);
      },
    );

    testWidgets(
      'older gateway 405 on POST /api/skills hides New skill button with no error noise',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'skills') {
              return CapabilityResponse(
                200,
                jsonEncode(_installedSkillsFixture),
              );
            }
            if (method == 'POST' && path == 'skills') {
              return const CapabilityResponse(
                405,
                '{"detail":"Method Not Allowed"}',
              );
            }
            if (path.startsWith('skills/hub/')) {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            return const CapabilityResponse(200, '{}');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('skill-create-open')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('skill-create-name')),
          'my-skill',
        );
        await tester.enterText(
          find.byKey(const Key('skill-create-description')),
          'Short trigger.',
        );
        await tester.enterText(
          find.byKey(const Key('skill-create-body')),
          'Follow these steps.',
        );
        await tester.tap(find.byKey(const Key('skill-create-submit')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('skill-create-open')), findsNothing);
        expect(find.byKey(const Key('capability-error')), findsNothing);
      },
    );

    testWidgets(
      'New skill form fits 320px phone at 2.0x text with keyboard up and wide desktop',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') {
              return CapabilityResponse(
                200,
                jsonEncode(_installedSkillsFixture),
              );
            }
            return const CapabilityResponse(404, '{"detail":"Not Found"}');
          },
        );

        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);

        var keyboardHeight = 0.0;
        late StateSetter setInsets;
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              setInsets = setState;
              return MediaQuery(
                data: MediaQueryData(
                  size: const Size(320, 640),
                  textScaler: const TextScaler.linear(2.0),
                  viewInsets: EdgeInsets.only(bottom: keyboardHeight),
                ),
                child: wrap(admin),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('skill-create-open')));
        await tester.pumpAndSettle();
        setInsets(() => keyboardHeight = 260);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('skill-create-name')), findsOneWidget);
        expect(find.byKey(const Key('skill-create-submit')), findsOneWidget);

        // Wide desktop window with create-skill form open.
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(size: Size(1280, 800)),
            child: wrap(admin),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('skill-create-open')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('skill-create-body')), findsOneWidget);
      },
    );
  });
}
