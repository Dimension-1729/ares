import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/free_models/free_models_adapters.dart';
import 'package:hermes_android/core/free_models/free_models_models.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'production adapters classify the bounded real anonymous capture',
    () async {
      final capture =
          jsonDecode(
                File(
                  'artifacts/free-models/public-catalogs.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final contracts =
          jsonDecode(
                File(
                  'artifacts/free-models/source-contracts.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final summaries = <String, Object?>{};
      for (final adapter in FreeModelsAdapterRegistry.all) {
        final name = adapter.canonicalProvider;
        final expected = contracts['catalogues'][name]['rows'] as int;
        final client = MockClient((request) async {
          expect(
            request.headers.keys.any(
              (k) => [
                'authorization',
                'cookie',
                'x-api-key',
              ].contains(k.toLowerCase()),
            ),
            isFalse,
          );
          // The capture script has already traversed and checked the real pages;
          // this merged document deliberately tests normalisation, not pagination.
          return http.Response(jsonEncode(capture[name]), 200);
        });
        final fetched = await adapter.fetchCatalog(httpClient: client);
        expect(
          fetched.isComplete,
          isTrue,
          reason: '$name: ${fetched.errorMessage}',
        );
        expect(fetched.entries.length, expected);
        final free =
            fetched.entries
                .where((e) => e.price.isFree)
                .map((e) => e.modelId)
                .toList()
              ..sort();
        final counts = {
          for (final c in FreeModelPriceClassification.values)
            c.name: fetched.entries
                .where((e) => e.price.classification == c)
                .length,
        };
        summaries[name] = {
          'rows': expected,
          'classifications': counts,
          'free_model_ids': free,
        };
        client.close();
      }
      final report = {
        'captured_at_utc': capture['captured_at_utc'],
        'classified_by': 'Production FreeModelsAdapterRegistry',
        'providers': summaries,
      };
      File(
        'artifacts/free-models/classified-source-report.json',
      ).writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(report)}\n',
      );
      // ignore: avoid_print
      print(jsonEncode(report));
    },
    skip: Platform.environment['ARES_FREE_MODELS_LIVE_CAPTURE'] != '1'
        ? 'Opt in after tool/capture_free_models_catalogs.py; no network from Flutter tests.'
        : false,
  );
}
