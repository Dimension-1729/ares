// Lane 5: wider endpoint credential query checks and an installer that never
// exposes the legacy unauthenticated dashboard.
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/hermes_ssh_installer.dart';
import 'package:hermes_android/core/services/model_admin.dart';

void main() {
  group('endpoint credential query names', () {
    for (final name in [
      'api_key',
      'api-key',
      'apiKey',
      'x-api-key',
      'X_API_KEY',
      'access_token',
      'auth',
      'auth_token',
      'client_secret',
      'token',
      'key',
      'password',
    ]) {
      test('rejects $name', () {
        expect(
          endpointQueryHasCredential(Uri.parse('https://h/v1?$name=x')),
          isTrue,
        );
      });
    }
    for (final name in ['keyword', 'tokenizer', 'author', 'model', 'region']) {
      test('allows $name', () {
        expect(
          endpointQueryHasCredential(Uri.parse('https://h/v1?$name=x')),
          isFalse,
        );
      });
    }
  });

  test('the installer never opens the legacy dashboard on the network', () {
    expect(hermesInstallRunner, isNot(contains('dashboard --host 0.0.0.0')));
    expect(hermesInstallRunner, contains('receipt refused webapp_unavailable'));
  });
}
