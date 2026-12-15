import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/server_maintenance.dart';
import 'package:hermes_android/core/services/server_maintenance_diagnostics.dart';
import 'package:hermes_android/core/services/ssh_host_key_trust.dart';
import 'package:shared_preferences/shared_preferences.dart';

// A real ed25519 host public key and the fingerprint `ssh-keygen -lf` prints.
const _edLine =
    'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOqKeBsEDkBwxVTu0iDRQFIJwnb6FRCitUk6OY0gXq+O root@host';
const _edFingerprint = 'SHA256:qE7DINQygLvL65rC8Sg9X6JJCR6CfWr9J/+JuQGheCg';
const _other = 'SHA256:BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('fingerprints from public key files', () {
    test('matches ssh-keygen -lf for a real ed25519 key', () {
      expect(sshFingerprintFromPublicKeyLine(_edLine), _edFingerprint);
      expect(sshFingerprintPattern.hasMatch(_edFingerprint), isTrue);
    });

    test('rejects lines that are not public keys', () {
      for (final line in [
        '',
        '# comment',
        'ssh-ed25519',
        'ssh-ed25519 !!!notbase64',
        // Valid base64 whose embedded type does not match the declared one.
        'ssh-rsa AAAAC3NzaC1lZDI1NTE5AAAAIOqKeBsEDkBwxVTu0iDRQFIJwnb6FRCitUk6OY0gXq+O',
        '-----BEGIN OPENSSH PRIVATE KEY-----',
      ]) {
        expect(sshFingerprintFromPublicKeyLine(line), isNull, reason: line);
      }
    });

    test('collects every key line across files', () {
      expect(
        sshFingerprintsFromPublicKeyFiles(['$_edLine\n', 'junk\n$_edLine']),
        {_edFingerprint},
      );
      expect(sshFingerprintsFromPublicKeyFiles(['nothing']), isEmpty);
    });
  });

  group('HostKeyResolver', () {
    HostKeyResolver withProbe(String? key, {void Function()? onProbe}) =>
        HostKeyResolver(
          probe: (_, _) async {
            onProbe?.call();
            return key;
          },
        );

    test('a typed fingerprint wins and nothing is probed', () async {
      var probed = false;
      final r = await withProbe(
        _edFingerprint,
        onProbe: () => probed = true,
      ).resolve(host: 'h', port: 22, manualFingerprint: ' $_other ');
      expect(r, isA<HostKeyTrusted>());
      expect((r as HostKeyTrusted).fingerprint, _other);
      expect(r.source, HostKeySource.manual);
      expect(probed, isFalse);
    });

    test('unreachable server', () async {
      final r = await withProbe(
        null,
      ).resolve(host: 'h', port: 22, manualFingerprint: '');
      expect(r, isA<HostKeyUnreachable>());
    });

    test('gateway-reported key is trusted and remembered', () async {
      final r = await withProbe(_edFingerprint).resolve(
        host: 'H',
        port: 22,
        manualFingerprint: '',
        gatewayKeys: () async => {_other, _edFingerprint},
      );
      expect((r as HostKeyTrusted).source, HostKeySource.gateway);
      expect(await const SshHostPinStore().read('h', 22), _edFingerprint);
    });

    test('a key the gateway does not report is a mismatch', () async {
      final r = await withProbe(_edFingerprint).resolve(
        host: 'h',
        port: 22,
        manualFingerprint: '',
        gatewayKeys: () async => {_other},
      );
      expect(r, isA<HostKeyMismatch>());
      expect((r as HostKeyMismatch).againstGateway, isTrue);
      expect(await const SshHostPinStore().read('h', 22), isNull);
    });

    test(
      'no gateway keys: first use asks, remembered key passes, a changed key fails',
      () async {
        final resolver = withProbe(_edFingerprint);
        Future<HostKeyResolution> go() => resolver.resolve(
          host: 'h',
          port: 2222,
          manualFingerprint: '',
          gatewayKeys: () async => throw StateError('older gateway'),
        );
        expect(await go(), isA<HostKeyNeedsConfirmation>());
        await const SshHostPinStore().remember('h', 2222, _edFingerprint);
        final again = await go();
        expect((again as HostKeyTrusted).source, HostKeySource.remembered);
        await const SshHostPinStore().remember('h', 2222, _other);
        final changed = await go();
        expect((changed as HostKeyMismatch).againstGateway, isFalse);
      },
    );

    test('pins are per host and port', () async {
      await const SshHostPinStore().remember('h', 22, _edFingerprint);
      expect(await const SshHostPinStore().read('h', 2222), isNull);
      expect(await const SshHostPinStore().read('other', 22), isNull);
    });
  });

  group('busy readiness', () {
    test('busy plus work-unknown is only busy', () {
      expect(
        maintenanceReasonsOnlyBusy(['root_active_work_unknown', 'root_busy']),
        isTrue,
      );
      expect(maintenanceReasonsOnlyBusy(['voice_busy']), isTrue);
    });

    test('unknown work alone, or with a real blocker, is not just busy', () {
      expect(maintenanceReasonsOnlyBusy(['root_active_work_unknown']), isFalse);
      expect(
        maintenanceReasonsOnlyBusy(['root_busy', 'baseline_mismatch']),
        isFalse,
      );
      expect(maintenanceReasonsOnlyBusy(const []), isFalse);
    });

    test('root and backend busy read as busy', () {
      for (final code in [
        'root_busy',
        'backend_busy',
        'root_active_work_unknown',
      ]) {
        expect(
          classifyBackendReason(code),
          MaintenanceBackendReasonGroup.busy,
          reason: code,
        );
      }
    });
  });
}
