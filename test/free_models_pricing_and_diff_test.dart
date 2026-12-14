import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_adapters.dart';
import 'package:hermes_android/core/free_models/free_models_diff.dart';
import 'package:hermes_android/core/free_models/free_models_models.dart';
import 'package:hermes_android/core/free_models/free_models_pricing.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Map<String, dynamic> fixtures;

  setUpAll(() {
    final raw = File(
      'test/fixtures/free_models/sanitized_catalogs.json',
    ).readAsStringSync();
    fixtures = jsonDecode(raw) as Map<String, dynamic>;
  });

  group('Catalog pricing & fixtures classification', () {
    test(
      'parses sanitized OpenRouter, Nous, Vercel, and Kilo fixtures truthfully',
      () async {
        final client = MockClient((req) async {
          expect(req.headers.containsKey('authorization'), isFalse);
          expect(req.headers.containsKey('cookie'), isFalse);
          expect(req.headers.containsKey('x-api-key'), isFalse);
          final host = req.url.host;
          if (host == 'openrouter.ai') {
            return http.Response(jsonEncode(fixtures['openrouter']), 200);
          }
          if (host == 'inference-api.nousresearch.com') {
            return http.Response(jsonEncode(fixtures['nous']), 200);
          }
          if (host == 'ai-gateway.vercel.sh') {
            return http.Response(jsonEncode(fixtures['vercel']), 200);
          }
          if (host == 'api.kilo.ai') {
            return http.Response(jsonEncode(fixtures['kilo']), 200);
          }
          return http.Response('not found', 404);
        });

        final orRes = await FreeModelsAdapterRegistry.openRouter.fetchCatalog(
          httpClient: client,
        );
        expect(orRes.isComplete, isTrue);
        final orById = {for (final e in orRes.entries) e.modelId: e};
        expect(orById['meta/muse-ember-1.1:free']!.price.isFree, isTrue);
        expect(orById['~recursive/flint-latest:free']!.price.isFree, isTrue);
        // Zero prompt/completion + non-zero request charge MUST NOT be free.
        expect(orById['amazon/rerank-v1']!.price.isFree, isFalse);
        expect(orById['amazon/rerank-v1']!.price.isPaid, isTrue);
        expect(
          orById['amazon/rerank-v1']!.price.nonZeroDimensions,
          contains('request'),
        );
        // Dynamic -1 router MUST NOT be free and MUST NOT be paid.
        expect(orById['~unbiased/pareto-latest']!.price.isUnknown, isTrue);

        final nousRes = await FreeModelsAdapterRegistry.nous.fetchCatalog(
          httpClient: client,
        );
        expect(nousRes.isComplete, isTrue);
        final nousById = {for (final e in nousRes.entries) e.modelId: e};
        expect(nousById['upstage/solar-mini-4-5:free']!.price.isFree, isTrue);
        expect(
          nousById['upstage/solar-mini-4-5:free']!.synthesizedFreeVariant,
          isTrue,
        );
        expect(nousById['upstage/solar-mini-4-5']!.price.isPaid, isTrue);

        final vercelRes = await FreeModelsAdapterRegistry.vercel.fetchCatalog(
          httpClient: client,
        );
        expect(vercelRes.isComplete, isTrue);
        final vercelById = {for (final e in vercelRes.entries) e.modelId: e};
        expect(vercelById['meta/muse-ember-1.1']!.price.isPaid, isTrue);

        final kiloRes = await FreeModelsAdapterRegistry.kilo.fetchCatalog(
          httpClient: client,
        );
        expect(kiloRes.isComplete, isTrue);
        final kiloById = {for (final e in kiloRes.entries) e.modelId: e};
        expect(kiloById['kilo-auto/free']!.price.isFree, isTrue);
        expect(kiloById['kilo-auto/free']!.price.isExplicitFreeFlag, isTrue);
        expect(
          kiloById['deepseek/deepseek-v4.1-flash-1017']!.price.isPaid,
          isTrue,
        );
      },
    );

    test(
      'distinguishes all-zero dimensions from overrides, -1/NaN/junk, subscription, and rate limits',
      () {
        final zeroWithLimits = classifyOpenRouterLikePricing({
          'id': 'limited/free',
          'pricing': {
            'prompt': '0',
            'completion': '0.0',
            'request': '0',
            'image': '0',
            'web_search': '0',
            'internal_reasoning': '0',
          },
          'per_request_limits': {'requests_per_minute': 20},
        });
        expect(zeroWithLimits.isFree, isTrue);

        final entry = normalizeCatalogItem(
          canonicalProvider: 'openrouter',
          item: {
            'id': 'limited/free',
            'pricing': {'prompt': '0', 'completion': '0'},
            'per_request_limits': {'rpm': 10},
          },
          price: zeroWithLimits,
          pricingUrl: 'https://openrouter.ai/models',
        )!;
        expect(entry.isRateLimited, isTrue);
        expect(entry.price.isFree, isTrue);

        final positiveOverride = classifyOpenRouterLikePricing({
          'id': 'override/paid',
          'pricing': {
            'prompt': '0',
            'completion': '0',
            'overrides': {
              'tier1': {'prompt': '0.000001'},
            },
          },
        });
        expect(positiveOverride.isFree, isFalse);
        expect(positiveOverride.isPaid, isTrue);
        expect(positiveOverride.hasConditionalOverrides, isTrue);

        final subscription = classifyOpenRouterLikePricing({
          'id': 'sub/model',
          'billing_mode': 'subscription',
          'isFree': true,
          'pricing': {'prompt': '0', 'completion': '0'},
        }, honorKiloFreeFlag: true);
        expect(
          subscription.classification,
          FreeModelPriceClassification.subscriptionOnly,
        );
        expect(subscription.isFree, isFalse);
        expect(subscription.isPaid, isFalse);

        for (final bad in ['-1', 'NaN', 'Infinity', 'not-a-number', '', null]) {
          final res = classifyOpenRouterLikePricing({
            'id': 'bad/$bad',
            'pricing': {'prompt': bad, 'completion': '0'},
          });
          expect(res.isUnknown, isTrue, reason: 'bad=$bad');
          expect(res.isFree, isFalse, reason: 'bad=$bad');
          expect(res.isPaid, isFalse, reason: 'bad=$bad');
        }
      },
    );

    test(
      'maps configured provider aliases and keeps unsupported custom hosts truthful',
      () {
        expect(
          resolveConfiguredProviderMapping(
            configuredSlug: 'open-router',
          ).canonicalProvider,
          'openrouter',
        );
        expect(
          resolveConfiguredProviderMapping(
            configuredSlug: 'nousresearch',
          ).canonicalProvider,
          'nous',
        );
        expect(
          resolveConfiguredProviderMapping(
            configuredSlug: 'ai-gateway',
          ).canonicalProvider,
          'vercel',
        );
        expect(
          resolveConfiguredProviderMapping(
            configuredSlug: 'custom:local-vllm',
            endpointUrl: 'https://vllm.internal/v1',
          ).pricingSupported,
          isFalse,
        );
        expect(
          resolveConfiguredProviderMapping(
            configuredSlug: 'custom:my-or',
            endpointUrl: 'https://openrouter.ai/api/v1',
          ).pricingSupported,
          isTrue,
        );
        expect(
          resolveConfiguredProviderMapping(
            configuredSlug: 'openai',
          ).pricingSupported,
          isFalse,
        );
      },
    );
  });

  group('Catalog completeness, pagination, and network safeguards', () {
    test(
      'traverses real pagination and rejects truncated pagination or redirect leaks',
      () async {
        final pagedClient = MockClient((req) async {
          final offset =
              int.tryParse(req.url.queryParameters['offset'] ?? '0') ?? 0;
          if (offset == 0) {
            return http.Response(
              jsonEncode({
                'total_count': 2,
                'links': {'next': '/api/v1/models?limit=500&offset=1'},
                'data': [
                  {
                    'id': 'a/one:free',
                    'pricing': {'prompt': '0', 'completion': '0'},
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'total_count': 2,
              'links': {'next': null},
              'data': [
                {
                  'id': 'b/two:free',
                  'pricing': {'prompt': '0', 'completion': '0'},
                },
              ],
            }),
            200,
          );
        });
        final complete = await FreeModelsAdapterRegistry.openRouter
            .fetchCatalog(httpClient: pagedClient);
        expect(complete.isComplete, isTrue);
        expect(complete.entries.map((e) => e.modelId), [
          'a/one:free',
          'b/two:free',
        ]);

        final truncatedClient = MockClient((req) async {
          return http.Response(
            jsonEncode({
              'total_count': 10,
              'data': [
                {
                  'id': 'a/one:free',
                  'pricing': {'prompt': '0', 'completion': '0'},
                },
              ],
            }),
            200,
          );
        });
        final truncated = await FreeModelsAdapterRegistry.openRouter
            .fetchCatalog(httpClient: truncatedClient);
        expect(truncated.isComplete, isFalse);

        final crossHostRedirect = MockClient((req) async {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://evil.example/leak'},
          );
        });
        final redirected = await FreeModelsAdapterRegistry.nous.fetchCatalog(
          httpClient: crossHostRedirect,
        );
        expect(redirected.isComplete, isFalse);
      },
    );

    test(
      'treats ambiguous empty 200 and 401/403/429/500 as incomplete non-removal',
      () async {
        for (final status in [401, 403, 429, 500]) {
          final client = MockClient((_) async => http.Response('err', status));
          final res = await FreeModelsAdapterRegistry.nous.fetchCatalog(
            httpClient: client,
          );
          expect(res.status, CatalogFetchStatus.incompleteOrError);
        }

        final ambiguousEmpty = MockClient(
          (_) async => http.Response(jsonEncode({'data': []}), 200),
        );
        final ambiguousRes = await FreeModelsAdapterRegistry.nous.fetchCatalog(
          httpClient: ambiguousEmpty,
        );
        expect(ambiguousRes.isComplete, isFalse);

        final confirmedEmpty = MockClient(
          (_) async =>
              http.Response(jsonEncode({'data': [], 'complete': true}), 200),
        );
        final confirmedRes = await FreeModelsAdapterRegistry.nous.fetchCatalog(
          httpClient: confirmedEmpty,
        );
        expect(confirmedRes.isComplete, isTrue);
        expect(confirmedRes.explicitlyConfirmedEmpty, isTrue);
      },
    );
  });

  group('Pure diff engine state machine', () {
    FreeModelEntry makeEntry(
      String id, {
      FreeModelPriceClassification cls = FreeModelPriceClassification.free,
      List<String> aliases = const [],
      bool retired = false,
      double? prompt,
      double? completion,
    }) {
      return FreeModelEntry(
        canonicalProvider: 'openrouter',
        modelId: id,
        price: FreeModelPrice(
          classification: cls,
          promptPerToken:
              prompt ??
              (cls == FreeModelPriceClassification.free ? 0 : 0.000001),
          completionPerToken:
              completion ??
              (cls == FreeModelPriceClassification.free ? 0 : 0.000002),
          summaryLabel: cls == FreeModelPriceClassification.paid
              ? r'$1.00/M in'
              : 'Free',
        ),
        aliases: aliases,
        isExplicitRetired: retired,
      );
    }

    const completeCoverage = AssignmentCoverage(
      status: AssignmentCoverageStatus.complete,
      mainChecked: true,
      fallbackChecked: true,
      auxiliaryChecked: true,
      botsChecked: true,
      sessionOverridesChecked: true,
    );

    const sampleAssignment = FreeModelAssignment(
      kind: FreeModelAllocationKind.botProfile,
      configuredProvider: 'openrouter',
      canonicalProvider: 'openrouter',
      modelId: 'm/one:free',
      targetLabel: 'Agent: Coder',
    );

    test(
      'initial seed emits zero alerts; new and newly-free emit once; errors preserve baseline',
      () {
        final t0 = DateTime.utc(2026, 12, 11, 10, 0);
        final seedOutcome = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: null,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [
              makeEntry('m/one:free'),
              makeEntry('m/paid', cls: FreeModelPriceClassification.paid),
            ],
            fetchedAtUtc: t0,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t0,
        );
        expect(seedOutcome.events, isEmpty);
        expect(seedOutcome.nextBaseline.hasSeededBaseline, isTrue);
        expect(seedOutcome.nextBaseline.records.keys, ['m/one:free']);

        // Error fetch keeps baseline stale without removals.
        final errOutcome = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: seedOutcome.nextBaseline,
          fetchResult: const CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.incompleteOrError,
            entries: [],
            errorMessage: 'HTTP 429',
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t0.add(const Duration(minutes: 10)),
        );
        expect(errOutcome.events, isEmpty);
        expect(errOutcome.nextBaseline.isStale, isTrue);
        expect(errOutcome.nextBaseline.records.keys, ['m/one:free']);

        // Previously paid model now free -> emitted once as newFree.
        final t1 = t0.add(const Duration(minutes: 20));
        final newOutcome = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: seedOutcome.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [makeEntry('m/one:free'), makeEntry('m/paid')],
            fetchedAtUtc: t1,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t1,
        );
        expect(newOutcome.events.length, 1);
        expect(newOutcome.events.single.type, FreeModelAlertType.newFree);
        expect(newOutcome.events.single.modelId, 'm/paid');
        expect(
          newOutcome.nextBaseline.records['m/paid']!.status,
          FreeModelStatus.newFree,
        );

        // Next poll settles newFree -> available with 0 new events.
        final t2 = t1.add(const Duration(minutes: 10));
        final settleOutcome = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: newOutcome.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [makeEntry('m/one:free'), makeEntry('m/paid')],
            fetchedAtUtc: t2,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t2,
        );
        expect(settleOutcome.events, isEmpty);
        expect(
          settleOutcome.nextBaseline.records['m/paid']!.status,
          FreeModelStatus.available,
        );
      },
    );

    test(
      'removal requires >=2 separated complete checks or explicit retired; republished increments generation',
      () {
        final t0 = DateTime.utc(2026, 12, 11, 10, 0);
        final seeded = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: null,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [makeEntry('m/one:free'), makeEntry('m/unassigned:free')],
            fetchedAtUtc: t0,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t0,
        ).nextBaseline;

        // Strike 1 (missing from catalog): NOT removed yet.
        final t1 = t0.add(const Duration(minutes: 60));
        final strike1 = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: seeded,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: const [],
            explicitlyConfirmedEmpty: true,
            fetchedAtUtc: t1,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t1,
        );
        expect(strike1.events, isEmpty);
        expect(
          strike1.nextBaseline.records['m/one:free']!.status,
          FreeModelStatus.available,
        );
        expect(strike1.nextBaseline.records['m/one:free']!.missingStrikes, 1);

        // Immediate double-tap 1 minute later MUST NOT confirm removal.
        final tooSoon = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: strike1.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: const [],
            explicitlyConfirmedEmpty: true,
            fetchedAtUtc: t1.add(const Duration(minutes: 1)),
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t1.add(const Duration(minutes: 1)),
        );
        expect(tooSoon.events, isEmpty);
        expect(
          tooSoon.nextBaseline.records['m/one:free']!.status,
          FreeModelStatus.available,
        );

        // Stale / unknown assignment coverage MUST suppress assignedRemoved alerts.
        final t2 = t1.add(const Duration(minutes: 10));
        final unauthStrike2 = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: tooSoon.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: const [],
            explicitlyConfirmedEmpty: true,
            fetchedAtUtc: t2,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: AssignmentCoverage.unknown,
          nowUtc: t2,
        );
        expect(unauthStrike2.events, isEmpty);

        // Separated complete check with authoritative coverage confirms removal
        // ONLY alerts for assigned model, NOT unassigned model!
        final strike2 = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: tooSoon.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: const [],
            explicitlyConfirmedEmpty: true,
            fetchedAtUtc: t2,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t2,
        );
        expect(strike2.events.length, 1);
        expect(strike2.events.single.type, FreeModelAlertType.assignedRemoved);
        expect(strike2.events.single.modelId, 'm/one:free');
        expect(
          strike2.nextBaseline.records['m/one:free']!.status,
          FreeModelStatus.removed,
        );
        expect(
          strike2.nextBaseline.records['m/unassigned:free']!.status,
          FreeModelStatus.removed,
        );

        // Republished later -> generation increments from 1 to 2.
        final t3 = t2.add(const Duration(hours: 2));
        final repub = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: strike2.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [makeEntry('m/one:free')],
            fetchedAtUtc: t3,
          ),
          providerAssignments: const [sampleAssignment],
          coverage: completeCoverage,
          nowUtc: t3,
        );
        expect(repub.events.single.generation, 2);
        expect(
          repub.events.single.eventId,
          isNot(
            equals(
              FreeModelAlertEvent(
                type: FreeModelAlertType.newFree,
                scopeKey: 's1',
                canonicalProvider: 'openrouter',
                modelId: 'm/one:free',
                generation: 1,
                entry: makeEntry('m/one:free'),
              ).eventId,
            ),
          ),
        );
      },
    );

    test(
      'distinguishes paid transition, unknown -1 non-paid, identity renames, and explicit retired',
      () {
        final t0 = DateTime.utc(2026, 12, 11, 10, 0);
        final seeded = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: null,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [
              makeEntry('m/one:free', aliases: ['m/one-canonical']),
              makeEntry('m/dyn:free'),
              makeEntry('m/retiring:free'),
            ],
            fetchedAtUtc: t0,
          ),
          providerAssignments: const [
            sampleAssignment,
            FreeModelAssignment(
              kind: FreeModelAllocationKind.auxiliary,
              configuredProvider: 'openrouter',
              canonicalProvider: 'openrouter',
              modelId: 'm/retiring:free',
              targetLabel: 'Aux: web_extract',
            ),
          ],
          coverage: completeCoverage,
          nowUtc: t0,
        ).nextBaseline;

        // Rename (`m/one:free` -> `m/one-v2:free` carrying alias `m/one-canonical`)
        // + `m/dyn:free` becoming `-1` (NOT paid!) + `m/retiring:free` marked retired.
        final t1 = t0.add(const Duration(minutes: 10));
        final renamed = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: seeded,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [
              makeEntry('m/one-v2:free', aliases: ['m/one-canonical']),
              makeEntry(
                'm/dyn:free',
                cls: FreeModelPriceClassification.dynamicOrUnknown,
              ),
              makeEntry('m/retiring:free', retired: true),
            ],
            fetchedAtUtc: t1,
          ),
          providerAssignments: const [
            sampleAssignment,
            FreeModelAssignment(
              kind: FreeModelAllocationKind.auxiliary,
              configuredProvider: 'openrouter',
              canonicalProvider: 'openrouter',
              modelId: 'm/retiring:free',
              targetLabel: 'Aux: web_extract',
            ),
          ],
          coverage: completeCoverage,
          nowUtc: t1,
        );
        // Rename must NOT emit removal or duplicate newFree!
        expect(renamed.events.where((e) => e.modelId.contains('one')), isEmpty);
        // `-1` dynamic must NOT emit paid/removed!
        expect(renamed.events.where((e) => e.modelId == 'm/dyn:free'), isEmpty);
        // Explicit retired emits immediate assignedRemoved!
        expect(renamed.events.length, 1);
        expect(renamed.events.single.type, FreeModelAlertType.assignedRemoved);
        expect(renamed.events.single.modelId, 'm/retiring:free');

        // Confirmed zero -> paid transition on assigned `m/one-v2:free` emits assignedBecamePaid.
        final t2 = t1.add(const Duration(minutes: 10));
        final becamePaid = FreeModelsDiffEngine.applyFetch(
          scopeKey: 's1',
          canonicalProvider: 'openrouter',
          sourceUrl: 'https://openrouter.ai/api/v1/models',
          previousBaseline: renamed.nextBaseline,
          fetchResult: CatalogAdapterFetchResult(
            canonicalProvider: 'openrouter',
            sourceUrl: 'https://openrouter.ai/api/v1/models',
            status: CatalogFetchStatus.complete,
            entries: [
              makeEntry(
                'm/one-v2:free',
                aliases: ['m/one-canonical'],
                cls: FreeModelPriceClassification.paid,
              ),
              makeEntry(
                'm/dyn:free',
                cls: FreeModelPriceClassification.dynamicOrUnknown,
              ),
            ],
            fetchedAtUtc: t2,
          ),
          providerAssignments: const [
            FreeModelAssignment(
              kind: FreeModelAllocationKind.fallback,
              configuredProvider: 'openrouter',
              canonicalProvider: 'openrouter',
              modelId: 'm/one-v2:free',
              targetLabel: 'Fallback #1',
            ),
          ],
          coverage: completeCoverage,
          nowUtc: t2,
        );
        expect(becamePaid.events.length, 1);
        expect(
          becamePaid.events.single.type,
          FreeModelAlertType.assignedBecamePaid,
        );
        expect(
          becamePaid.nextBaseline.records['m/one-v2:free']!.status,
          FreeModelStatus.noLongerFree,
        );
      },
    );
  });
}
