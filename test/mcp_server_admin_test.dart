import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/capability_pages.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

// Wire fixtures copied from Hermes Agent v1.0.0:
// - GET /api/mcp/servers: hermes_cli/web_routers/mcp.py:76,
//   hermes_cli/web_server_mcp.py:84-109 (_mcp_server_summary)
// - DELETE /api/mcp/servers/{name}: hermes_cli/web_routers/mcp.py:166-184
// - POST /api/mcp/servers/{name}/auth: hermes_cli/web_routers/mcp.py:221-281
// - GET/DELETE /api/mcp/oauth/flows/{flow_id}: hermes_cli/web_routers/mcp.py:297-320
// - DashboardOAuthFlow.snapshot(): tools/mcp/auth/flows.py:175-186
// - PUT /api/mcp/servers/{name}/tools: hermes_cli/web_routers/mcp.py:376-393,
//   MCPServerToolsUpdate in hermes_cli/web_models.py:419-422
// - GET /api/config?include_defaults=false: hermes_cli/web_routers/config_env.py:82-93
//   (read_raw_config) and apps/desktop/src/lib/mcp-servers.ts:73-83 (getServers)
// - PUT /api/mcp/servers: hermes_cli/web_routers/mcp.py:143-163,
//   MCPServersReplace in hermes_cli/web_models.py:410-413,
//   apps/desktop/src/app/capabilities/mcp/mcp-doc.ts:5-27

const _serversFixture = {
  'servers': [
    {
      'name': 'linear',
      'transport': 'http',
      'url': 'https://mcp.linear.app/mcp',
      'command': null,
      'args': <String>[],
      'env': <String, String>{},
      'auth': 'oauth',
      'enabled': true,
      'tools': {
        'include': ['list_issues', 'create_issue'],
      },
      'source': 'config',
      'plugin': null,
    },
    {
      'name': 'local-fs',
      'transport': 'stdio',
      'url': null,
      'command': 'npx',
      'args': ['-y', '@modelcontextprotocol/server-filesystem'],
      'env': <String, String>{},
      'auth': null,
      'enabled': true,
      'tools': {
        'exclude': ['delete_file'],
      },
      'source': 'config',
      'plugin': null,
    },
    {
      'name': 'plugin-srv',
      'transport': 'http',
      'url': 'https://plugin.example/mcp',
      'command': null,
      'args': <String>[],
      'env': <String, String>{},
      'auth': 'header',
      'enabled': true,
      'tools': null,
      'source': 'plugin',
      'plugin': 'example-plugin',
    },
  ],
};

void main() {
  group('MCP server admin wire contracts', () {
    test(
      'GET /api/mcp/servers parses transport, auth, source and tool filters',
      () async {
        // Contract: hermes_cli/web_routers/mcp.py:76, web_server_mcp.py:84-109
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query]);
            return CapabilityResponse(200, jsonEncode(_serversFixture));
          },
        );

        final servers = await admin.mcpServers();

        expect(calls, [
          [
            'GET',
            'mcp/servers',
            {'profile': 'work'},
          ],
        ]);
        expect(servers, hasLength(3));

        final linear = servers[0];
        expect(linear.name, 'linear');
        expect(linear.transport, 'http');
        expect(linear.url, 'https://mcp.linear.app/mcp');
        expect(linear.auth, 'oauth');
        expect(linear.canRemove, isTrue);
        expect(linear.supportsOAuth, isTrue);
        expect(linear.toolsFilter?.include, ['list_issues', 'create_issue']);
        expect(linear.toolsFilter?.exclude, isNull);

        final local = servers[1];
        expect(local.transport, 'stdio');
        expect(local.supportsOAuth, isFalse);
        expect(local.canRemove, isTrue);
        expect(local.toolsFilter?.exclude, ['delete_file']);

        final pluginSrv = servers[2];
        expect(pluginSrv.isPlugin, isTrue);
        expect(pluginSrv.canRemove, isFalse);
        expect(pluginSrv.supportsOAuth, isFalse); // header auth, not OAuth
      },
    );

    test(
      'DELETE /api/mcp/servers/{name} encodes server name and passes profile',
      () async {
        // Contract: hermes_cli/web_routers/mcp.py:166-184
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query]);
            return const CapabilityResponse(200, '{"ok":true}');
          },
        );

        await admin.removeMcpServer('my server');

        expect(calls, [
          [
            'DELETE',
            'mcp/servers/my%20server',
            {'profile': 'work'},
          ],
        ]);
      },
    );

    test('distinguishes missing route 404 from server-not-found 404', () async {
      final oldGateway = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(404, '{"detail":"Not Found"}'),
      );
      final missingServer = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(
              404,
              '{"detail":"Server \'ghost\' not found"}',
            ),
      );

      await expectLater(
        oldGateway.removeMcpServer('linear'),
        throwsA(
          isA<CapabilityException>().having(
            (e) => e.notSupported,
            'notSupported',
            isTrue,
          ),
        ),
      );
      await expectLater(
        missingServer.removeMcpServer('ghost'),
        throwsA(
          isA<CapabilityException>().having(
            (e) => e.notSupported,
            'notSupported',
            isFalse,
          ),
        ),
      );
    });

    test(
      'OAuth start, poll and cancel pin exact routes and snapshot shape',
      () async {
        // Contract: hermes_cli/web_routers/mcp.py:221-320,
        // tools/mcp/auth/flows.py:175-186
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query]);
            if (method == 'POST' && path == 'mcp/servers/linear/auth') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'flow_id': 'flow-123',
                  'server_name': 'linear',
                  'status': 'authorization_required',
                  'authorization_url':
                      'https://auth.linear.app/authorize?state=s1',
                  'error': null,
                }),
              );
            }
            if (method == 'GET' && path == 'mcp/oauth/flows/flow-123') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'flow_id': 'flow-123',
                  'server_name': 'linear',
                  'status': 'approved',
                  'authorization_url':
                      'https://auth.linear.app/authorize?state=s1',
                  'error': null,
                  'tools': [
                    {'name': 'list_issues', 'description': 'List issues'},
                    {'name': 'create_issue', 'description': 'Create issue'},
                  ],
                }),
              );
            }
            if (method == 'DELETE' && path == 'mcp/oauth/flows/flow-123') {
              return const CapabilityResponse(
                200,
                '{"ok":true,"status":"error"}',
              );
            }
            return const CapabilityResponse(500, '{}');
          },
        );

        final started = await admin.startMcpOAuth('linear');
        expect(started.flowId, 'flow-123');
        expect(started.status, 'authorization_required');
        expect(started.isPending, isTrue);
        expect(
          started.authorizationUrl,
          'https://auth.linear.app/authorize?state=s1',
        );

        final polled = await admin.pollMcpOAuthFlow('flow-123');
        expect(polled.isApproved, isTrue);
        expect(polled.tools, ['list_issues', 'create_issue']);

        final cancelled = await admin.cancelMcpOAuthFlow('flow-123');
        expect(cancelled, 'error');

        expect(calls, [
          [
            'POST',
            'mcp/servers/linear/auth',
            {'profile': 'work'},
          ],
          [
            'GET',
            'mcp/oauth/flows/flow-123',
            {'profile': 'work'},
          ],
          [
            'DELETE',
            'mcp/oauth/flows/flow-123',
            {'profile': 'work'},
          ],
        ]);
      },
    );

    test('OAuth start rejects non-http(s) authorization URL', () async {
      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            CapabilityResponse(
              200,
              jsonEncode({
                'flow_id': 'flow-bad',
                'server_name': 'linear',
                'status': 'authorization_required',
                'authorization_url': 'javascript:alert(1)',
                'error': null,
              }),
            ),
      );

      await expectLater(
        admin.startMcpOAuth('linear'),
        throwsA(
          isA<CapabilityException>().having(
            (e) => e.reason,
            'reason',
            CapabilityFailure.invalidAuthorizationUrl,
          ),
        ),
      );
    });

    test(
      'PUT /api/mcp/servers/{name}/tools sends include, exclude and clear bodies',
      () async {
        // Contract: hermes_cli/web_routers/mcp.py:376-393,
        // MCPServerToolsUpdate in hermes_cli/web_models.py:419-422
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query, body]);
            final req = body is Map ? body : const {};
            return CapabilityResponse(
              200,
              jsonEncode({
                'ok': true,
                'name': 'linear',
                'tools': req.isEmpty ? null : req,
              }),
            );
          },
        );

        final inc = await admin.setMcpServerTools(
          'linear',
          include: const [' list_issues ', 'list_issues', ''],
        );
        expect(inc?.include, ['list_issues']);

        final exc = await admin.setMcpServerTools(
          'linear',
          exclude: const ['delete_issue'],
        );
        expect(exc?.exclude, ['delete_issue']);

        final cleared = await admin.setMcpServerTools('linear');
        expect(cleared, isNull);

        expect(calls, [
          [
            'PUT',
            'mcp/servers/linear/tools',
            {'profile': 'work'},
            {
              'include': ['list_issues'],
            },
          ],
          [
            'PUT',
            'mcp/servers/linear/tools',
            {'profile': 'work'},
            {
              'exclude': ['delete_issue'],
            },
          ],
          [
            'PUT',
            'mcp/servers/linear/tools',
            {'profile': 'work'},
            <String, Object?>{},
          ],
        ]);
      },
    );

    test(
      'GET /api/config?include_defaults=false and PUT /api/mcp/servers pin raw config wire shapes',
      () async {
        // Contract: hermes_cli/web_routers/config_env.py:82-93,
        // hermes_cli/web_routers/mcp.py:143-163,
        // MCPServersReplace in hermes_cli/web_models.py:410-413
        final calls = <List<Object?>>[];
        final admin = CapabilityAdmin(
          profile: 'work',
          rest: (method, path, {query, body, timeout}) async {
            calls.add([method, path, query, body]);
            if (method == 'GET' && path == 'config') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'model': 'openai/gpt-5',
                  'mcp_servers': {
                    'linear': {
                      'url': 'https://mcp.linear.app/mcp',
                      'headers': {
                        'Authorization': r'Bearer ${MCP_LINEAR_API_KEY}',
                      },
                    },
                    'broken-null-entry': null,
                  },
                }),
              );
            }
            if (method == 'PUT' && path == 'mcp/servers') {
              return const CapabilityResponse(200, '{"ok":true}');
            }
            return const CapabilityResponse(500, '{}');
          },
        );

        final doc = await admin.mcpServersConfig();
        expect(doc.redactedPaths, isEmpty);
        expect(doc.servers.keys, ['linear']);
        expect(
          (doc.servers['linear']!['headers']! as Map)['Authorization'],
          r'Bearer ${MCP_LINEAR_API_KEY}',
        );

        await admin.replaceMcpServers(doc.servers);

        expect(calls, [
          [
            'GET',
            'config',
            {'include_defaults': 'false', 'profile': 'work'},
            null,
          ],
          [
            'PUT',
            'mcp/servers',
            {'profile': 'work'},
            {
              'servers': {
                'linear': {
                  'url': 'https://mcp.linear.app/mcp',
                  'headers': {'Authorization': r'Bearer ${MCP_LINEAR_API_KEY}'},
                },
              },
            },
          ],
        ]);
      },
    );

    test(
      'parseMcpServersJson validates JSON with line/column, wrapper shapes and normalisation',
      () {
        // Contract: apps/desktop/src/app/capabilities/mcp/mcp-doc.ts:5-27,
        // apps/desktop/src/lib/mcp-servers.ts:16-24
        final wrapped = parseMcpServersJson(
          '{"mcpServers":{"fs":{"command":"npx","type":"stdio"}}}',
        );
        expect(wrapped['fs'], {'command': 'npx', 'transport': 'stdio'});

        final snake = parseMcpServersJson(
          '{"mcp_servers":{"remote":{"url":"https://example.com/mcp"}}}',
        );
        expect(snake['remote'], {'url': 'https://example.com/mcp'});

        final bare = parseMcpServersJson(
          '{"remote":{"url":"https://example.com/mcp"}}',
        );
        expect(bare['remote'], {'url': 'https://example.com/mcp'});

        expect(
          () => parseMcpServersJson('{\n  "mcpServers": {\n    "a": \n  }\n}'),
          throwsA(
            isA<McpConfigParseException>()
                .having(
                  (e) => e.kind,
                  'kind',
                  McpConfigParseErrorKind.syntaxError,
                )
                .having((e) => e.line, 'line', 4)
                .having((e) => e.column, 'column', 3),
          ),
        );

        expect(
          () => parseMcpServersJson('["not-an-object"]'),
          throwsA(
            isA<McpConfigParseException>().having(
              (e) => e.kind,
              'kind',
              McpConfigParseErrorKind.rootNotObject,
            ),
          ),
        );

        expect(
          () => parseMcpServersJson('{"command":"npx"}'),
          throwsA(
            isA<McpConfigParseException>().having(
              (e) => e.kind,
              'kind',
              McpConfigParseErrorKind.unwrappedSingleServer,
            ),
          ),
        );

        expect(
          () => parseMcpServersJson('{"mcpServers":[]}'),
          throwsA(
            isA<McpConfigParseException>().having(
              (e) => e.kind,
              'kind',
              McpConfigParseErrorKind.wrapperNotObject,
            ),
          ),
        );

        expect(
          () => parseMcpServersJson('{"mcpServers":{"bad":"not-an-object"}}'),
          throwsA(
            isA<McpConfigParseException>()
                .having(
                  (e) => e.kind,
                  'kind',
                  McpConfigParseErrorKind.entryNotObject,
                )
                .having((e) => e.detail, 'detail', 'bad'),
          ),
        );
      },
    );

    test(
      'redacted credential markers are detected and refused before PUT /api/mcp/servers',
      () async {
        // Contract: hermes_cli/web_routers/_common.py:169-180,
        // hermes_cli/config_credential_values.py:176-199
        var sentPut = false;
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'PUT') sentPut = true;
            return const CapabilityResponse(200, '{"ok":true}');
          },
        );

        final paths = findRedactedMcpCredentialPaths({
          'srv': {
            'command': 'npx',
            'env': {
              'API_KEY': '«redacted:sk-1...7890»',
              'TOKEN': '***',
              'LEGACY': 'sk-1...7890',
              'SAFE_REF': r'${MCP_SRV_API_KEY}',
              'NORMAL': 'production',
            },
            'headers': {'Authorization': 'Bearer ***'},
          },
        });
        expect(
          paths,
          unorderedEquals([
            'srv.env.API_KEY',
            'srv.env.TOKEN',
            'srv.env.LEGACY',
            'srv.headers.Authorization',
          ]),
        );

        await expectLater(
          admin.replaceMcpServers({
            'srv': {
              'command': 'npx',
              'env': {'API_KEY': '«redacted:sk-1...7890»'},
            },
          }),
          throwsA(
            isA<CapabilityException>().having(
              (e) => e.reason,
              'reason',
              CapabilityFailure.redactedMcpCredentials,
            ),
          ),
        );
        expect(sentPut, isFalse);
      },
    );
  });

  group('MCP server admin UI', () {
    Widget wrap(
      CapabilityAdmin admin, {
      ExternalUrlLauncher? launcher,
      Duration pollInterval = const Duration(milliseconds: 50),
    }) {
      return MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: CapabilityAdminScreen(
          admin: admin,
          launchExternalUrl: launcher,
          oauthPollInterval: pollInterval,
        ),
      );
    }

    testWidgets(
      'remove MCP server requires confirmation and hides remove on plugin servers',
      (tester) async {
        final servers = List<Map<String, Object?>>.from(
          (_serversFixture['servers']! as List).map(
            (e) => Map<String, Object?>.from(e as Map),
          ),
        );
        final deletes = <String>[];
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(200, jsonEncode({'servers': servers}));
            }
            if (method == 'DELETE' && path.startsWith('mcp/servers/')) {
              deletes.add(path);
              final name = Uri.decodeComponent(
                path.substring('mcp/servers/'.length),
              );
              servers.removeWhere((s) => s['name'] == name);
              return const CapabilityResponse(200, '{"ok":true}');
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();

        // Plugin server cannot be removed; config servers can.
        expect(find.byKey(const Key('mcp-remove-plugin-srv')), findsNothing);
        expect(find.byKey(const Key('mcp-remove-linear')), findsOneWidget);

        // Cancel confirmation does not send DELETE.
        await tester.tap(find.byKey(const Key('mcp-remove-linear')));
        await tester.pumpAndSettle();
        expect(find.text('Remove linear?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(deletes, isEmpty);

        // Confirm sends DELETE and refreshes list.
        await tester.tap(find.byKey(const Key('mcp-remove-linear')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-remove-mcp')));
        await tester.pumpAndSettle();

        expect(deletes, ['mcp/servers/linear']);
        expect(find.text('linear'), findsNothing);
      },
    );

    testWidgets(
      'OAuth sign-in opens browser, polls to approval and supports cancel',
      (tester) async {
        final launched = <Uri>[];
        final cancelled = <String>[];
        var pollCount = 0;
        var approveOnSecondPoll = true;

        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(200, jsonEncode(_serversFixture));
            }
            if (method == 'POST' && path == 'mcp/servers/linear/auth') {
              pollCount = 0;
              return CapabilityResponse(
                200,
                jsonEncode({
                  'flow_id': 'flow-1',
                  'server_name': 'linear',
                  'status': 'authorization_required',
                  'authorization_url':
                      'https://auth.linear.app/authorize?state=ok',
                  'error': null,
                }),
              );
            }
            if (method == 'GET' && path == 'mcp/oauth/flows/flow-1') {
              pollCount += 1;
              if (approveOnSecondPoll && pollCount >= 2) {
                return CapabilityResponse(
                  200,
                  jsonEncode({
                    'flow_id': 'flow-1',
                    'server_name': 'linear',
                    'status': 'approved',
                    'authorization_url':
                        'https://auth.linear.app/authorize?state=ok',
                    'error': null,
                    'tools': [
                      {'name': 'list_issues', 'description': ''},
                      {'name': 'create_issue', 'description': ''},
                    ],
                  }),
                );
              }
              return CapabilityResponse(
                200,
                jsonEncode({
                  'flow_id': 'flow-1',
                  'server_name': 'linear',
                  'status': 'authorization_required',
                  'authorization_url':
                      'https://auth.linear.app/authorize?state=ok',
                  'error': null,
                }),
              );
            }
            if (method == 'DELETE' && path == 'mcp/oauth/flows/flow-1') {
              cancelled.add(path);
              return const CapabilityResponse(
                200,
                '{"ok":true,"status":"error"}',
              );
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(
          wrap(
            admin,
            launcher: (uri) async {
              launched.add(uri);
              return true;
            },
            pollInterval: const Duration(milliseconds: 50),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();

        // Only HTTP non-header server has OAuth button.
        expect(find.byKey(const Key('mcp-oauth-linear')), findsOneWidget);
        expect(find.byKey(const Key('mcp-oauth-local-fs')), findsNothing);
        expect(find.byKey(const Key('mcp-oauth-plugin-srv')), findsNothing);

        // Start flow -> launches browser -> bounded pumps reach approval.
        await tester.tap(find.byKey(const Key('mcp-oauth-linear')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        expect(launched, [
          Uri.parse('https://auth.linear.app/authorize?state=ok'),
        ]);
        expect(
          find.byKey(const Key('mcp-oauth-status-waiting')),
          findsOneWidget,
        );

        await tester.pump(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          find.byKey(const Key('mcp-oauth-status-approved')),
          findsOneWidget,
        );
        expect(find.textContaining('2 tools'), findsOneWidget);
        await tester.tap(find.byKey(const Key('mcp-oauth-done')));
        await tester.pumpAndSettle();

        // Now verify cancel while pending sends DELETE /api/mcp/oauth/flows/flow-1.
        approveOnSecondPoll = false;
        await tester.tap(find.byKey(const Key('mcp-oauth-linear')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        await tester.tap(find.byKey(const Key('mcp-oauth-cancel')));
        await tester.pumpAndSettle();
        expect(cancelled, ['mcp/oauth/flows/flow-1']);
      },
    );

    testWidgets('tool filter editor loads probed tools and persists filter', (
      tester,
    ) async {
      Object? savedBody;
      final admin = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async {
          if (method == 'GET' && path == 'mcp/servers') {
            return CapabilityResponse(200, jsonEncode(_serversFixture));
          }
          if (method == 'POST' && path == 'mcp/servers/linear/test') {
            return CapabilityResponse(
              200,
              jsonEncode({
                'ok': true,
                'tools': [
                  {'name': 'list_issues'},
                  {'name': 'create_issue'},
                  {'name': 'archive_issue'},
                ],
              }),
            );
          }
          if (method == 'PUT' && path == 'mcp/servers/linear/tools') {
            savedBody = body;
            return CapabilityResponse(
              200,
              jsonEncode({'ok': true, 'name': 'linear', 'tools': body}),
            );
          }
          return const CapabilityResponse(200, '[]');
        },
      );

      await tester.pumpWidget(wrap(admin));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connectors'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('mcp-tools-linear')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mcp-filter-load-tools')));
      await tester.pumpAndSettle();

      // Uncheck create_issue and check archive_issue.
      await tester.tap(find.byKey(const Key('mcp-filter-tool-create_issue')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('mcp-filter-tool-archive_issue')));
      await tester.pump();

      await tester.tap(find.byKey(const Key('mcp-filter-save')));
      await tester.pumpAndSettle();

      expect(savedBody, {
        'include': ['list_issues', 'archive_issue'],
      });
    });

    testWidgets(
      'older gateway 404 hides remove, OAuth and tool filter with no error noise',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(200, jsonEncode(_serversFixture));
            }
            if (method == 'DELETE' && path == 'mcp/servers/linear') {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            if (method == 'POST' && path == 'mcp/servers/linear/auth') {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            if (method == 'PUT' && path == 'mcp/servers/linear/tools') {
              return const CapabilityResponse(404, '{"detail":"Not Found"}');
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();

        // Remove 404 -> hides remove controls silently.
        await tester.tap(find.byKey(const Key('mcp-remove-linear')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-remove-mcp')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mcp-remove-linear')), findsNothing);
        expect(find.byKey(const Key('connector-error')), findsNothing);

        // OAuth 404 -> hides OAuth controls silently.
        await tester.tap(find.byKey(const Key('mcp-oauth-linear')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mcp-oauth-linear')), findsNothing);
        expect(find.byKey(const Key('connector-error')), findsNothing);

        // Tool filter 404 -> hides tool filter controls silently.
        await tester.tap(find.byKey(const Key('mcp-tools-linear')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mcp-filter-save')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mcp-tools-linear')), findsNothing);
        expect(find.byKey(const Key('connector-error')), findsNothing);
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
          if (method == 'GET' && path == 'mcp/servers') {
            return CapabilityResponse(200, jsonEncode(_serversFixture));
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
      await tester.ensureVisible(find.text('Connectors'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connectors'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('linear'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('linear'), findsOneWidget);
    });

    testWidgets(
      'raw MCP config editor validates locally with line/column, shows server errors verbatim, saves and refreshes',
      (tester) async {
        final rawServers = <String, Map<String, Object?>>{
          'linear': {'url': 'https://mcp.linear.app/mcp', 'auth': 'oauth'},
        };
        final listServers = <Map<String, Object?>>[
          {
            'name': 'linear',
            'transport': 'http',
            'url': 'https://mcp.linear.app/mcp',
            'auth': 'oauth',
            'enabled': true,
            'source': 'config',
          },
        ];
        final puts = <Object?>[];
        var serverErrorOnNextPut = false;

        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(
                200,
                jsonEncode({'servers': listServers}),
              );
            }
            if (method == 'GET' && path == 'config') {
              return CapabilityResponse(
                200,
                jsonEncode({'mcp_servers': rawServers}),
              );
            }
            if (method == 'PUT' && path == 'mcp/servers') {
              puts.add(body);
              if (serverErrorOnNextPut) {
                serverErrorOnNextPut = false;
                return const CapabilityResponse(
                  400,
                  '{"detail":"Server \'plugin-srv\' is provided by plugin \'example-plugin\' and cannot be modified"}',
                );
              }
              final next = (body! as Map)['servers']! as Map;
              rawServers
                ..clear()
                ..addAll({
                  for (final e in next.entries)
                    '${e.key}': Map<String, Object?>.from(e.value as Map),
                });
              listServers
                ..clear()
                ..addAll([
                  for (final e in rawServers.entries)
                    {
                      'name': e.key,
                      'transport': e.value['url'] != null ? 'http' : 'stdio',
                      'url': e.value['url'],
                      'command': e.value['command'],
                      'enabled': true,
                      'source': 'config',
                    },
                ]);
              return const CapabilityResponse(200, '{"ok":true}');
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('mcp-edit-config')));
        await tester.pumpAndSettle();

        // Save button is disabled until an edit is made.
        final saveBtn = tester.widget<FilledButton>(
          find.byKey(const Key('mcp-config-save')),
        );
        expect(saveBtn.onPressed, isNull);

        // Invalid JSON shows line and column error and sends nothing.
        await tester.enterText(
          find.byKey(const Key('mcp-config-editor')),
          '{\n  "mcpServers": {\n    "broken": \n  }\n}',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('mcp-config-save')));
        await tester.pumpAndSettle();

        expect(puts, isEmpty);
        expect(find.byKey(const Key('mcp-config-error')), findsOneWidget);
        expect(find.textContaining('line 4, column 3'), findsOneWidget);

        // Server 400 validation error is shown verbatim next to the editor.
        serverErrorOnNextPut = true;
        await tester.enterText(
          find.byKey(const Key('mcp-config-editor')),
          jsonEncode({
            'mcpServers': {
              'plugin-srv': {'url': 'https://plugin.example/mcp'},
            },
          }),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('mcp-config-save')));
        await tester.pumpAndSettle();

        expect(puts, hasLength(1));
        expect(
          find.textContaining(
            "Server 'plugin-srv' is provided by plugin 'example-plugin' and cannot be modified",
          ),
          findsOneWidget,
        );

        // Valid save sends PUT /api/mcp/servers, closes editor, and re-reads list.
        await tester.enterText(
          find.byKey(const Key('mcp-config-editor')),
          jsonEncode({
            'mcpServers': {
              'docs': {
                'command': 'npx',
                'args': ['-y', 'docs-mcp'],
              },
            },
          }),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('mcp-config-save')));
        await tester.pumpAndSettle();

        expect(puts, hasLength(2));
        expect(puts.last, {
          'servers': {
            'docs': {
              'command': 'npx',
              'args': ['-y', 'docs-mcp'],
            },
          },
        });
        expect(find.text('docs'), findsOneWidget);
        expect(find.text('linear'), findsNothing);
      },
    );

    testWidgets(
      'raw MCP config editor warns on redacted values, refuses saving markers, and warns before discarding edits',
      (tester) async {
        var putCount = 0;
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(200, jsonEncode(_serversFixture));
            }
            if (method == 'GET' && path == 'config') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'mcp_servers': {
                    'secret-srv': {
                      'command': 'npx',
                      'env': {'API_KEY': '«redacted:sk-1...7890»'},
                    },
                  },
                }),
              );
            }
            if (method == 'PUT' && path == 'mcp/servers') {
              putCount++;
              return const CapabilityResponse(200, '{"ok":true}');
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('mcp-edit-config')));
        await tester.pumpAndSettle();

        // Warning banner displayed for redacted value on read.
        expect(
          find.byKey(const Key('mcp-config-redacted-warning')),
          findsOneWidget,
        );
        expect(find.textContaining('secret-srv.env.API_KEY'), findsOneWidget);

        // Editing an unrelated field while keeping the redaction marker is refused locally.
        await tester.enterText(
          find.byKey(const Key('mcp-config-editor')),
          jsonEncode({
            'mcpServers': {
              'secret-srv': {
                'command': 'uvx',
                'env': {'API_KEY': '«redacted:sk-1...7890»'},
              },
            },
          }),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('mcp-config-save')));
        await tester.pumpAndSettle();

        expect(putCount, 0);
        expect(find.byKey(const Key('mcp-config-error')), findsOneWidget);

        // Cancel with unsaved edits prompts before discarding.
        await tester.tap(find.byKey(const Key('mcp-config-cancel')));
        await tester.pumpAndSettle();
        expect(find.text('Discard unsaved changes?'), findsOneWidget);

        // Keep editing retains draft.
        await tester.tap(find.byKey(const Key('mcp-config-keep-editing')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mcp-config-editor')), findsOneWidget);

        // Confirm discard closes editor without saving.
        await tester.tap(find.byKey(const Key('mcp-config-cancel')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mcp-config-confirm-discard')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('mcp-config-editor')), findsNothing);
        expect(putCount, 0);
      },
    );

    testWidgets(
      'older gateway 405 on PUT /api/mcp/servers hides Edit configuration with no error noise',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(200, jsonEncode(_serversFixture));
            }
            if (method == 'GET' && path == 'config') {
              return CapabilityResponse(
                200,
                jsonEncode({'mcp_servers': <String, Object?>{}}),
              );
            }
            if (method == 'PUT' && path == 'mcp/servers') {
              return const CapabilityResponse(
                405,
                '{"detail":"Method Not Allowed"}',
              );
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        await tester.pumpWidget(wrap(admin));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('mcp-edit-config')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('mcp-config-editor')),
          '{"mcpServers":{"x":{"command":"npx"}}}',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('mcp-config-save')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('mcp-edit-config')), findsNothing);
        expect(find.byKey(const Key('connector-error')), findsNothing);
      },
    );

    testWidgets(
      'raw MCP config editor fits 320px phone at 2.0x text with keyboard up and wide desktop',
      (tester) async {
        final admin = CapabilityAdmin(
          rest: (method, path, {query, body, timeout}) async {
            if (method == 'GET' && path == 'mcp/servers') {
              return CapabilityResponse(200, jsonEncode(_serversFixture));
            }
            if (method == 'GET' && path == 'config') {
              return CapabilityResponse(
                200,
                jsonEncode({
                  'mcp_servers': {
                    'linear': {'url': 'https://mcp.linear.app/mcp'},
                  },
                }),
              );
            }
            return const CapabilityResponse(200, '[]');
          },
        );

        // 320px phone at 2.0x text scale with software keyboard up.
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
        await tester.ensureVisible(find.text('Connectors'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('mcp-edit-config')),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mcp-edit-config')));
        await tester.pumpAndSettle();

        // Raise the software keyboard while editing on a 320px phone at 2.0x text.
        setInsets(() => keyboardHeight = 260);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('mcp-config-editor')), findsOneWidget);
        expect(find.byKey(const Key('mcp-config-save')), findsOneWidget);

        // Wide desktop window with the editor open.
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(size: Size(1280, 800)),
            child: wrap(admin),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Connectors'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('mcp-edit-config')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('mcp-config-editor')), findsOneWidget);
        expect(find.byKey(const Key('mcp-config-save')), findsOneWidget);
      },
    );
  });
}
