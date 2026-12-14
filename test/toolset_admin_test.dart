import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/capability_pages.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

// Wire fixtures copied from Hermes Agent v1.0.0:
// - GET /api/tools/toolsets: hermes_cli/web_routers/tools.py:234-281
// - PUT /api/tools/toolsets/{name}: hermes_cli/web_routers/tools.py:284-345,
//   ToolsetToggle in hermes_cli/web_models.py:570-572
// - GET /api/tools/toolsets/{name}/config: hermes_cli/web_routers/tools.py:348-431
// - GET /api/tools/toolsets/{name}/models: hermes_cli/web_routers/tools.py:434-471
// - PUT /api/tools/toolsets/{name}/model: hermes_cli/web_routers/tools.py:474-503,
//   ToolsetModelSelect in hermes_cli/web_models.py:580-583
// - PUT /api/tools/toolsets/{name}/env: hermes_cli/web_routers/tools.py:591-629,
//   ToolsetEnvUpdate in hermes_cli/web_models.py:585-587

const _toolsetsFixture = [
  {
    'name': 'image_gen',
    'label': 'Image Generation',
    'description': 'Generate images using AI models',
    'platform': 'cli',
    'platform_label': 'CLI',
    'enabled': true,
    'available': true,
    'configured': false,
    'tools': ['image_generate'],
  },
  {
    'name': 'web',
    'label': 'Web Tools',
    'description': 'Search and extract web pages',
    'platform': 'cli',
    'platform_label': 'CLI',
    'enabled': false,
    'available': false,
    'configured': true,
    'tools': ['web_search', 'web_extract'],
  },
];

Map<String, Object?> _imageGenConfig({bool falKeySet = false}) => {
  'name': 'image_gen',
  'has_category': true,
  'active_provider': 'FAL.ai',
  'providers': [
    {
      'name': 'FAL.ai',
      'badge': '',
      'tag': '',
      'env_vars': [
        {
          'key': 'FAL_KEY',
          'prompt': 'FAL API Key',
          'url': 'https://fal.ai/dashboard/keys',
          'default': null,
          'is_set': falKeySet,
        },
      ],
      'post_setup': null,
      'requires_nous_auth': false,
      'managed_nous_feature': null,
      'is_active': true,
      'status': falKeySet ? 'ready' : 'needs_keys',
    },
  ],
};

Map<String, Object?> _imageGenModels({
  String current = 'fal-ai/flux-pro/v1.1',
}) => {
  'name': 'image_gen',
  'has_models': true,
  'provider': 'FAL.ai',
  'plugin': 'fal',
  'models': [
    {
      'id': 'fal-ai/flux-pro/v1.1',
      'display': 'FLUX 1.1 Pro',
      'speed': 'Fast',
      'strengths': 'Photorealism',
      'price': r'$0.04',
    },
    {
      'id': 'fal-ai/recraft-v3',
      'display': 'Recraft V3',
      'speed': 'Medium',
      'strengths': 'Vector & design',
      'price': r'$0.05',
    },
  ],
  'current': current,
  'default': 'fal-ai/flux-pro/v1.1',
};

void main() {
  group('Toolset admin wire contracts', () {
    test(
      'GET /api/tools/toolsets and PUT /api/tools/toolsets/{name} pin exact shapes',
      () async {
        // Contract: hermes_cli/web_routers/tools.py:234-345
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query, body]);
            if (method == 'GET' && path == 'tools/toolsets') {
              return CapabilityResponse(200, jsonEncode(_toolsetsFixture));
            }
            if (method == 'PUT' && path == 'tools/toolsets/web') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'ok': true,
                  'name': 'web',
                  'platform': 'cli',
                  'enabled': true,
                  'post_setup_started': null,
                }),
              );
            }
            return const CapabilityResponse(500, '{}');
          },
        );

        final list = await admin.toolsets();
        expect(list, hasLength(2));
        expect(list[0].name, 'image_gen');
        expect(list[0].displayName, 'Image Generation');
        expect(list[0].enabled, isTrue);
        expect(list[0].configured, isFalse);
        expect(list[1].name, 'web');
        expect(list[1].enabled, isFalse);
        expect(list[1].configured, isTrue);

        final toggled = await admin.setToolsetEnabled('web', true);
        expect(toggled.name, 'web');
        expect(toggled.enabled, isTrue);
        expect(toggled.postSetupStarted, isNull);

        expect(calls, [
          [
            'GET',
            'tools/toolsets',
            {'profile': 'work'},
            null,
          ],
          [
            'PUT',
            'tools/toolsets/web',
            {'profile': 'work'},
            {'enabled': true},
          ],
        ]);
      },
    );

    test(
      'PUT /api/tools/toolsets/{name}/env sends keys and scrubs secrets from errors',
      () async {
        // Contract: hermes_cli/web_routers/tools.py:591-629,
        // ToolsetEnvUpdate in hermes_cli/web_models.py:585-587
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query, body]);
            if (body is Map &&
                (body['env'] as Map)['FAL_KEY'] == 'bad-secret-value') {
              return const CapabilityResponse(
                400,
                '{"detail":"Rejected bad-secret-value"}',
              );
            }
            return CapabilityResponse(
              200,
              jsonEncode({
                'ok': true,
                'name': 'image_gen',
                'saved': ['FAL_KEY'],
                'skipped': <String>[],
                'is_set': {'FAL_KEY': true},
              }),
            );
          },
        );

        final saved = await admin.saveToolsetEnv('image_gen', {
          'FAL_KEY': ' fal-secret-1234 ',
          'EMPTY_KEY': '   ',
        });
        expect(saved.saved, ['FAL_KEY']);
        expect(saved.isSet, {'FAL_KEY': true});
        expect(calls.first, [
          'PUT',
          'tools/toolsets/image_gen/env',
          {'profile': 'work'},
          {
            'env': {'FAL_KEY': 'fal-secret-1234'},
          },
        ]);

        // Echoed secrets in error messages must be scrubbed.
        await expectLater(
          admin.saveToolsetEnv('image_gen', {'FAL_KEY': 'bad-secret-value'}),
          throwsA(
            predicate<Object>(
              (error) =>
                  error is CapabilityException &&
                  !error.message.contains('bad-secret-value') &&
                  error.message.contains('[redacted]'),
            ),
          ),
        );

        // Submitting all-blank keys refuses locally before hitting the wire.
        await expectLater(
          admin.saveToolsetEnv('image_gen', {'FAL_KEY': '   '}),
          throwsA(
            isA<CapabilityException>().having(
              (e) => e.reason,
              'reason',
              CapabilityFailure.enterAtLeastOneApiKey,
            ),
          ),
        );
      },
    );

    test(
      'GET /models and PUT /model pin exact routes, query and body',
      () async {
        // Contract: hermes_cli/web_routers/tools.py:434-503,
        // ToolsetModelSelect in hermes_cli/web_models.py:580-583
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query, body]);
            if (method == 'GET' && path == 'tools/toolsets/image_gen/models') {
              return CapabilityResponse(200, jsonEncode(_imageGenModels()));
            }
            if (method == 'PUT' && path == 'tools/toolsets/image_gen/model') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'ok': true,
                  'name': 'image_gen',
                  'model': 'fal-ai/recraft-v3',
                  'plugin': 'fal',
                }),
              );
            }
            return const CapabilityResponse(500, '{}');
          },
        );

        final catalog = await admin.toolsetModels(
          'image_gen',
          provider: 'FAL.ai',
        );
        expect(catalog.hasModels, isTrue);
        expect(catalog.provider, 'FAL.ai');
        expect(catalog.plugin, 'fal');
        expect(catalog.current, 'fal-ai/flux-pro/v1.1');
        expect(catalog.defaultModel, 'fal-ai/flux-pro/v1.1');
        expect(catalog.models.map((m) => m.id), [
          'fal-ai/flux-pro/v1.1',
          'fal-ai/recraft-v3',
        ]);

        await admin.selectToolsetModel(
          'image_gen',
          'fal-ai/recraft-v3',
          provider: 'FAL.ai',
        );

        expect(calls, [
          [
            'GET',
            'tools/toolsets/image_gen/models',
            {'provider': 'FAL.ai', 'profile': 'work'},
            null,
          ],
          [
            'PUT',
            'tools/toolsets/image_gen/model',
            {'profile': 'work'},
            {'model': 'fal-ai/recraft-v3', 'provider': 'FAL.ai'},
          ],
        ]);
      },
    );
  });

  group('Toolset admin UI', () {
    Widget wrap(CapabilityAdmin admin) {
      return MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: CapabilityAdminScreen(admin: admin),
      );
    }

    testWidgets('toggle toolset, save write-only API key and pick model', (
      tester,
    ) async {
      final toolsets = _toolsetsFixture
          .map((e) => Map<String, Object?>.from(e))
          .toList();
      var falKeySet = false;
      var currentModel = 'fal-ai/flux-pro/v1.1';
      final envWrites = <Object?>[];
      final modelWrites = <Object?>[];
      final toggleWrites = <Object?>[];

      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async {
          if (method == 'GET' && path == 'tools/toolsets') {
            return CapabilityResponse(200, jsonEncode(toolsets));
          }
          if (method == 'GET' && path == 'tools/terminal/backends') {
            return const CapabilityResponse(
              200,
              '{"active":"local","backends":[]}',
            );
          }
          if (method == 'PUT' && path == 'tools/toolsets/web') {
            toggleWrites.add(body);
            toolsets[1]['enabled'] = (body! as Map)['enabled'];
            return CapabilityResponse(
              200,
              jsonEncode({
                'ok': true,
                'name': 'web',
                'enabled': toolsets[1]['enabled'],
              }),
            );
          }
          if (method == 'GET' && path == 'tools/toolsets/image_gen/config') {
            return CapabilityResponse(
              200,
              jsonEncode(_imageGenConfig(falKeySet: falKeySet)),
            );
          }
          if (method == 'PUT' && path == 'tools/toolsets/image_gen/env') {
            envWrites.add(body);
            falKeySet = true;
            return CapabilityResponse(
              200,
              jsonEncode({
                'ok': true,
                'name': 'image_gen',
                'saved': ['FAL_KEY'],
                'skipped': <String>[],
                'is_set': {'FAL_KEY': true},
              }),
            );
          }
          if (method == 'GET' && path == 'tools/toolsets/image_gen/models') {
            return CapabilityResponse(
              200,
              jsonEncode(_imageGenModels(current: currentModel)),
            );
          }
          if (method == 'PUT' && path == 'tools/toolsets/image_gen/model') {
            modelWrites.add(body);
            currentModel = (body! as Map)['model'] as String;
            return CapabilityResponse(
              200,
              jsonEncode({
                'ok': true,
                'name': 'image_gen',
                'model': currentModel,
                'plugin': 'fal',
              }),
            );
          }
          return const CapabilityResponse(200, '[]');
        },
      );

      await tester.pumpWidget(wrap(admin));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Backends'));
      await tester.pumpAndSettle();

      // 1. Toggle web toolset on.
      await tester.tap(find.byKey(const Key('toolset-enable-web')));
      await tester.pumpAndSettle();
      expect(toggleWrites, [
        {'enabled': true},
      ]);

      // 2. Open image_gen -> write-only API key field is obscured & empty.
      await tester.tap(find.byKey(const Key('toolset-row-image_gen')));
      await tester.pumpAndSettle();
      final keyFieldFinder = find.byKey(const Key('toolset-env-FAL_KEY'));
      await tester.ensureVisible(keyFieldFinder);
      final keyField = tester.widget<TextField>(keyFieldFinder);
      expect(keyField.obscureText, isTrue);
      expect(keyField.controller?.text, isEmpty);
      expect(find.text('Not set'), findsOneWidget);

      await tester.enterText(keyFieldFinder, 'sk-live-secret-9999');
      await tester.tap(find.byKey(const Key('toolset-env-save')));
      await tester.pumpAndSettle();

      expect(envWrites, [
        {
          'env': {'FAL_KEY': 'sk-live-secret-9999'},
        },
      ]);
      // Secret cleared immediately and never echoed back into UI.
      final updatedField = tester.widget<TextField>(keyFieldFinder);
      expect(updatedField.controller?.text, isEmpty);
      expect(find.textContaining('sk-live-secret-9999'), findsNothing);
      expect(find.text('Configured'), findsOneWidget);

      // 3. Pick image model.
      final modelPickerFinder = find.byKey(
        const ValueKey('toolset-model-picker-image_gen-fal-ai/flux-pro/v1.1'),
      );
      await tester.scrollUntilVisible(
        modelPickerFinder,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(modelPickerFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recraft V3').last);
      await tester.pumpAndSettle();

      expect(modelWrites, [
        {'model': 'fal-ai/recraft-v3', 'provider': 'FAL.ai'},
      ]);
      expect(find.textContaining('Vector & design'), findsOneWidget);
    });

    testWidgets(
      'older gateway 404 hides toggle, env keys and model picker silently',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'tools/toolsets') {
              return CapabilityResponse(200, jsonEncode(_toolsetsFixture));
            }
            if (method == 'GET' && path == 'tools/terminal/backends') {
              return const CapabilityResponse(
                200,
                '{"active":"local","backends":[]}',
              );
            }
            if (method == 'GET' && path == 'tools/toolsets/image_gen/config') {
              return CapabilityResponse(200, jsonEncode(_imageGenConfig()));
            }
            if (method == 'PUT' && path == 'tools/toolsets/image_gen') {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            if (method == 'GET' && path == 'tools/toolsets/image_gen/models') {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            if (method == 'PUT' && path == 'tools/toolsets/image_gen/env') {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Backends'));
        await tester.pumpAndSettle();

        // Toggle 404 -> hides switches with no error noise.
        await tester.tap(find.byKey(const Key('toolset-enable-image_gen')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('toolset-enable-image_gen')), findsNothing);
        expect(find.byKey(const Key('backends-error')), findsNothing);

        // Open image_gen -> models 404 silently hides model picker.
        await tester.tap(find.byKey(const Key('toolset-row-image_gen')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('toolset-model-meta')), findsNothing);
        expect(find.byKey(const Key('backends-error')), findsNothing);

        // Env save 404 -> hides API keys section and clears typed secret silently.
        await tester.enterText(
          find.byKey(const Key('toolset-env-FAL_KEY')),
          'temporary-secret',
        );
        await tester.tap(find.byKey(const Key('toolset-env-save')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('toolset-env-FAL_KEY')), findsNothing);
        expect(find.byKey(const Key('backends-error')), findsNothing);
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
          if (method == 'GET' && path == 'tools/toolsets') {
            return CapabilityResponse(200, jsonEncode(_toolsetsFixture));
          }
          if (method == 'GET' && path == 'tools/terminal/backends') {
            return const CapabilityResponse(
              200,
              '{"active":"local","backends":[]}',
            );
          }
          if (method == 'GET' && path == 'tools/toolsets/image_gen/config') {
            return CapabilityResponse(
              200,
              jsonEncode(_imageGenConfig(falKeySet: true)),
            );
          }
          if (method == 'GET' && path == 'tools/toolsets/image_gen/models') {
            return CapabilityResponse(200, jsonEncode(_imageGenModels()));
          }
          return const CapabilityResponse(200, '[]');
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
      await tester.ensureVisible(find.text('Backends'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Backends'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('toolset-row-image_gen')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('toolset-env-save')),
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
  });
}
