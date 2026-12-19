// The push/approval binding is an HMAC under a random per-install key kept in
// secure storage: cosmetic edits keep it, credential and authority edits
// change it, and an unkeyed (legacy) binding never matches.
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/core/services/mobile_push_service.dart';
import 'package:hermes_android/core/services/push_binding_key.dart';

class _Store implements PushBindingKeyStore {
  String? value;
  int writes = 0;
  bool fail = false;

  @override
  Future<String?> read() async {
    if (fail) throw StateError('keystore unavailable');
    return value;
  }

  @override
  Future<void> write(String next) async {
    if (fail) throw StateError('keystore unavailable');
    writes++;
    value = next;
  }
}

SavedConnection _connection() => SavedConnection(
  id: 'home',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: 'secret-key',
  dashboardPassword: 'dash-pass',
  dashboardUsername: 'sam',
  gatewayProfile: 'work',
);

void main() {
  setUp(PushBindingKey.debugReset);
  tearDown(PushBindingKey.debugReset);

  test('the key is created once, stored, and reused after a restart', () async {
    final store = _Store();
    await PushBindingKey.ensure(store: store);
    expect(PushBindingKey.durable, isTrue);
    expect(store.writes, 1);
    expect(base64Decode(store.value!), hasLength(32));
    final first = MobilePushService.binding(_connection());

    // A restart reads the same key back and writes nothing.
    PushBindingKey.debugReset();
    await PushBindingKey.ensure(store: store);
    expect(store.writes, 1);
    expect(MobilePushService.binding(_connection()), first);

    // Another install (another key) never produces the same binding.
    PushBindingKey.debugReset();
    await PushBindingKey.ensure(store: _Store());
    expect(MobilePushService.binding(_connection()), isNot(first));
  });

  test('a corrupt stored key is replaced, not trusted', () async {
    final store = _Store()..value = 'not base64!';
    await PushBindingKey.ensure(store: store);
    expect(PushBindingKey.durable, isTrue);
    expect(store.writes, 1);
    expect(base64Decode(store.value!), hasLength(32));
  });

  test('without the secure store the run key fails closed after a '
      'restart', () async {
    final store = _Store()..fail = true;
    await PushBindingKey.ensure(store: store);
    expect(PushBindingKey.durable, isFalse);
    final run = MobilePushService.binding(_connection());
    // Consistent within the run.
    expect(MobilePushService.binding(_connection()), run);
    PushBindingKey.debugReset();
    await PushBindingKey.ensure(store: store);
    expect(MobilePushService.binding(_connection()), isNot(run));
  });

  test('label and reconnect edits keep the binding', () async {
    await PushBindingKey.ensure(store: _Store());
    final c = _connection();
    final original = MobilePushService.binding(c);
    expect(MobilePushService.binding(c.copyWith(label: 'Renamed')), original);
    expect(
      MobilePushService.binding(c.copyWith(fleetReconnect: true)),
      original,
    );
  });

  test('credential, identity and authority edits revoke the binding', () async {
    await PushBindingKey.ensure(store: _Store());
    final c = _connection();
    final original = MobilePushService.binding(c);
    for (final changed in [
      c.copyWith(apiKey: 'other-key'),
      c.copyWith(dashboardPassword: 'other-pass'),
      c.copyWith(dashboardUsername: 'someone'),
      c.copyWith(host: '10.0.0.6'),
      c.copyWith(port: 9120),
      c.copyWith(useHttps: true),
      c.copyWith(gatewayProfile: 'home'),
      c.copyWith(gatewayPrefix: '/hermes'),
      c.copyWith(customHeaders: const {'X-Access': 'token'}),
      c.copyWith(deploymentToken: 'session-token'),
      SavedConnection(
        id: 'other',
        label: 'Home',
        host: '10.0.0.5',
        port: 9119,
        apiKey: 'secret-key',
        dashboardPassword: 'dash-pass',
        dashboardUsername: 'sam',
        gatewayProfile: 'work',
      ),
    ]) {
      expect(MobilePushService.binding(changed), isNot(original));
    }
  });

  test('legacy unkeyed bindings never verify', () async {
    await PushBindingKey.ensure(store: _Store());
    final c = _connection();
    final legacy = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              ...c.toMap(),
              'api_key': c.apiKey,
              'dashboard_password': c.dashboardPassword,
            }),
          ),
        )
        .toString();
    final unkeyed = sha256
        .convert(utf8.encode(jsonEncode(MobilePushService.bindingFields(c))))
        .toString();
    final binding = MobilePushService.binding(c);
    expect(binding, isNot(legacy));
    expect(binding, isNot(unkeyed));
    // The binding fields never carry the label or reconnect preference.
    expect(MobilePushService.bindingFields(c), isNot(contains('label')));
  });
}
