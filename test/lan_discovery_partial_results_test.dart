// The overall scan deadline must not throw away servers already found.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/lan_discovery_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _health = '{"status":"ok","platform":"hermes-agent","version":"test"}';

Future<List<InternetAddress>> _local() async => [
  InternetAddress('192.168.1.5'),
];

void main() {
  test(
    'servers found before the deadline are returned, not discarded',
    () async {
      final service = LanDiscoveryService(
        resolveAddresses: _local,
        maxHosts: 20,
        concurrency: 2,
        scanTimeout: const Duration(milliseconds: 50),
        clientFactory: () => MockClient((request) async {
          if (request.url.host == '192.168.1.1' &&
              request.url.scheme == 'http') {
            return http.Response(_health, 200);
          }
          // Every other host stalls past the deadline.
          return Completer<http.Response>().future;
        }),
      );
      final found = await service.discover();
      expect(found.map((server) => server.host), ['192.168.1.1']);
      expect(found.single.useHttps, isFalse);
    },
  );

  test('a deadline with nothing found still reports the timeout', () async {
    final service = LanDiscoveryService(
      resolveAddresses: _local,
      maxHosts: 4,
      concurrency: 2,
      scanTimeout: const Duration(milliseconds: 20),
      clientFactory: () => MockClient((_) => Completer<http.Response>().future),
    );
    await expectLater(service.discover(), throwsA(isA<TimeoutException>()));
  });

  test('a user cancel still returns nothing', () async {
    final service = LanDiscoveryService(
      resolveAddresses: _local,
      maxHosts: 20,
      concurrency: 2,
      clientFactory: () => MockClient((request) async {
        if (request.url.host == '192.168.1.1') {
          return http.Response(_health, 200);
        }
        return Completer<http.Response>().future;
      }),
    );
    final result = service.discover();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    service.cancel();
    expect(await result, isEmpty);
  });
}
