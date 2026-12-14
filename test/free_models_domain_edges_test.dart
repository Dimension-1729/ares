import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_adapters.dart';
import 'package:hermes_android/core/free_models/free_models_assignments.dart';
import 'package:hermes_android/core/free_models/free_models_diff.dart';
import 'package:hermes_android/core/free_models/free_models_models.dart';
import 'package:hermes_android/core/free_models/free_models_pricing.dart';
import 'package:hermes_android/core/models/client_certificate.dart';
import 'package:hermes_android/core/services/chat_model_override_store.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/server_profile_switcher.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fallback_config_contract.dart';

void main() {
  test(
    'durable scope fences gateway, profile, headers, account and mTLS replacement',
    () {
      final c = SavedConnection(
        id: 'same-id',
        label: 'Fixture',
        host: 'example.invalid',
        port: 443,
        useHttps: true,
        apiKey: 'fixture',
      );
      final scope = MonitorScopeIdentity.fromConnection(c);
      for (final replacement in [
        c.copyWith(host: 'other.invalid'),
        c.copyWith(apiKey: 'replacement'),
        c.copyWith(gatewayProfile: 'other-profile'),
        c.copyWith(customHeaders: {'X-Account': 'replacement'}),
        c.copyWith(
          clientCertificate: const ClientCertificateConfig(
            label: 'Fixture certificate',
            certificatePemPath: '/fixture/cert.pem',
            privateKeyPemPath: '/fixture/key.pem',
          ),
        ),
      ]) {
        expect(scope.isStillActiveFor(replacement), isFalse);
        expect(
          MonitorScopeIdentity.fromConnection(replacement).scopeKey,
          isNot(scope.scopeKey),
        );
      }
      expect(scope.isStillActiveFor(null), isFalse);
      expect(scope.isStillActiveFor(c), isTrue);
    },
  );

  test(
    'configured endpoint projection never copies credential-bearing URL parts',
    () {
      final mapping = resolveConfiguredProviderMapping(
        configuredSlug: 'custom:fixture',
        endpointUrl:
            'https://user:secret@openrouter.ai/key-in-path/v1?api_key=query-secret#private',
      );
      expect(mapping.endpointUrl, 'https://openrouter.ai');
      final encoded = jsonEncode(mapping.toJson());
      for (final secret in [
        'user:',
        'secret',
        'key-in-path',
        'query-secret',
        '#private',
      ]) {
        expect(encoded, isNot(contains(secret)));
      }
    },
  );

  test(
    'malformed rows, filtered flags and unsupported pagination never authorise removal',
    () async {
      for (final payload in [
        {
          'data': [42],
        },
        {
          'data': [
            {
              'id': 42,
              'pricing': {'prompt': '0', 'completion': '0'},
            },
          ],
        },
        {
          'data': [
            {'id': 'm'},
          ],
          'complete': false,
        },
        {
          'data': [
            {'id': 'm'},
          ],
          'policy_filtered': true,
        },
        {
          'data': [
            {'id': 'm'},
          ],
          'has_more': true,
        },
        {
          'data': [
            {'id': 'm'},
          ],
          'links': {'next': '/v1/models?page=2'},
        },
      ]) {
        final fetched = await FreeModelsAdapterRegistry.nous.fetchCatalog(
          httpClient: MockClient(
            (_) async => http.Response(jsonEncode(payload), 200),
          ),
        );
        expect(fetched.isComplete, isFalse, reason: '$payload');
      }
    },
  );

  test(
    'zero token prices without media charges do not prove media is free',
    () {
      for (final output in ['image', 'audio', 'video']) {
        expect(
          classifyOpenRouterLikePricing({
            'id': 'media',
            'architecture': {
              'output_modalities': [output],
            },
            'pricing': {'prompt': '0', 'completion': '0'},
          }).isUnknown,
          isTrue,
        );
      }
    },
  );

  test('an ambiguous empty result cannot be declared complete by a caller', () {
    expect(
      const CatalogAdapterFetchResult(
        canonicalProvider: 'openrouter',
        sourceUrl: 'https://openrouter.ai',
        status: CatalogFetchStatus.complete,
        entries: [],
      ).isComplete,
      isFalse,
    );
  });

  test(
    'stale assignment coverage does not call a retired model currently allocated',
    () {
      final now = DateTime.utc(2026, 12, 11, 12);
      const price = FreeModelPrice(
        classification: FreeModelPriceClassification.free,
      );
      const model = FreeModelEntry(
        canonicalProvider: 'openrouter',
        modelId: 'm/free',
        price: price,
      );
      final baseline = FreeModelsDiffEngine.applyFetch(
        scopeKey: 'scope',
        canonicalProvider: 'openrouter',
        sourceUrl: 'https://openrouter.ai',
        previousBaseline: null,
        fetchResult: const CatalogAdapterFetchResult(
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai',
          status: CatalogFetchStatus.complete,
          entries: [model],
        ),
        providerAssignments: const [],
        coverage: AssignmentCoverage.unknown,
        nowUtc: now,
      ).nextBaseline;
      final changed = FreeModelsDiffEngine.applyFetch(
        scopeKey: 'scope',
        canonicalProvider: 'openrouter',
        sourceUrl: 'https://openrouter.ai',
        previousBaseline: baseline,
        fetchResult: const CatalogAdapterFetchResult(
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai',
          status: CatalogFetchStatus.complete,
          entries: [
            FreeModelEntry(
              canonicalProvider: 'openrouter',
              modelId: 'm/free',
              price: price,
              isExplicitRetired: true,
            ),
          ],
        ),
        providerAssignments: const [
          FreeModelAssignment(
            kind: FreeModelAllocationKind.botProfile,
            configuredProvider: 'openrouter',
            canonicalProvider: 'openrouter',
            modelId: 'm/free',
            targetLabel: 'Agent fixture',
          ),
        ],
        coverage: AssignmentCoverage(
          status: AssignmentCoverageStatus.partial,
          mainChecked: false,
          fallbackChecked: false,
          auxiliaryChecked: false,
          botsChecked: true,
          sessionOverridesChecked: false,
          capturedAtUtc: now.subtract(const Duration(hours: 1)),
        ),
        nowUtc: now,
      );
      expect(
        changed.nextBaseline.records['m/free']!.status,
        FreeModelStatus.removed,
      );
      expect(changed.events, isEmpty);
    },
  );

  test(
    'real assignment collector reads main, fallback, auxiliary, bot and scoped saved chat without writes',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final connection = SavedConnection(
        id: 'c',
        label: 'Fixture',
        host: 'fixture.invalid',
        port: 443,
        apiKey: 'test',
        useHttps: true,
        gatewayProfile: 'research',
        dashboardProxied: true,
      );
      final store = ChatModelOverrideStore(prefs);
      await store.save(
        connectionIdentity: connectionProfileScopeKey('c', 'research'),
        sessionId: 'chat',
        provider: 'openrouter',
        model: 'chat/free',
      );
      await store.save(
        connectionIdentity: 'c',
        sessionId: 'foreign',
        provider: 'openrouter',
        model: 'foreign/free',
      );
      final requests = <http.Request>[];
      final client = DashboardClient.fromConnection(
        connection,
        httpClient: MockClient((request) async {
          requests.add(request);
          expect(request.method, 'GET');
          Object body;
          switch (request.url.path) {
            case '/openapi.json':
              body = fallbackConfigSchema();
            case '/api/model/info':
              body = {'provider': 'openrouter', 'model': 'main/free'};
            case '/api/model/options':
              body = {
                'provider': 'openrouter',
                'model': 'main/free',
                'providers': [
                  {
                    'slug': 'openrouter',
                    'name': 'OpenRouter',
                    'is_current': true,
                    'models': ['main/free'],
                  },
                ],
              };
            case '/api/config':
              body = {
                'fallback_providers': [
                  {'provider': 'openrouter', 'model': 'fallback/free'},
                ],
              };
            case '/api/model/auxiliary':
              body = {
                'tasks': [
                  {
                    'task': 'summary',
                    'provider': 'openrouter',
                    'model': 'aux/free',
                  },
                ],
              };
            case '/api/model/custom-endpoints':
              body = {'endpoints': []};
            default:
              return http.Response('{}', 404);
          }
          return http.Response(jsonEncode(body), 200);
        }),
      );
      addTearDown(client.close);
      final found = await FreeModelsAssignmentInventory.collect(
        connection: connection,
        prefs: prefs,
        dashboardClient: client,
        readBots: () async => const [
          BotRosterProfile(
            name: 'helper',
            path: '/fixture',
            isDefault: false,
            provider: 'openrouter',
            model: 'bot/free',
          ),
        ],
      );
      expect(
        found.assignments.map((a) => a.kind).toSet(),
        FreeModelAllocationKind.values.toSet(),
        reason:
            '${requests.map((r) => r.url.path).toList()} ${found.coverage.unavailableReasons}',
      );
      expect(found.assignments.map((a) => a.modelId).toSet(), {
        'main/free',
        'fallback/free',
        'aux/free',
        'bot/free',
        'chat/free',
      });
      expect(found.coverage.status, AssignmentCoverageStatus.partial);
      expect(
        found.coverage.unavailableReasons.join(' '),
        contains('unselected profiles'),
      );
      for (final request in requests.where(
        (r) =>
            r.url.path.startsWith('/api/model/') || r.url.path == '/api/config',
      )) {
        final botAllocation =
            request.url.path == '/api/config' ||
            request.url.path == '/api/model/auxiliary';
        expect(
          request.url.queryParameters['profile'],
          botAllocation ? isIn(['research', 'helper']) : 'research',
        );
      }
      for (final path in ['/api/config', '/api/model/auxiliary']) {
        expect(
          requests
              .where((r) => r.url.path == path)
              .map((r) => r.url.queryParameters['profile'])
              .toSet(),
          {'research', 'helper'},
        );
      }
    },
  );
}
