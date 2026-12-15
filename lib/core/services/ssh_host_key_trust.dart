import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Public host key files a gateway host normally has. Public keys are not
/// secrets; their fingerprints identify the machine the gateway runs on.
const sshHostPublicKeyPaths = <String>[
  '/etc/ssh/ssh_host_ed25519_key.pub',
  '/etc/ssh/ssh_host_ecdsa_key.pub',
  '/etc/ssh/ssh_host_rsa_key.pub',
];

final RegExp sshFingerprintPattern = RegExp(r'^SHA256:[A-Za-z0-9+/]{43}$');

/// The OpenSSH `SHA256:` fingerprint of one `authorized_keys`-style public key
/// line (`type base64 [comment]`), exactly as `ssh-keygen -lf` prints it, or
/// null when the line is not a public key.
String? sshFingerprintFromPublicKeyLine(String line) {
  final parts = line.trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return null;
  final type = parts[0];
  if (!(type.startsWith('ssh-') || type.startsWith('ecdsa-'))) return null;
  final List<int> blob;
  try {
    blob = base64.decode(parts[1]);
  } on FormatException {
    return null;
  }
  // The blob starts with its own length-prefixed type name.
  if (blob.length < 4 + type.length) return null;
  final nameLength =
      (blob[0] << 24) | (blob[1] << 16) | (blob[2] << 8) | blob[3];
  if (nameLength != type.length ||
      ascii.decode(blob.sublist(4, 4 + nameLength), allowInvalid: true) !=
          type) {
    return null;
  }
  final digest = base64.encode(sha256.convert(blob).bytes).replaceAll('=', '');
  return 'SHA256:$digest';
}

/// Every fingerprint found in the given public key file contents.
Set<String> sshFingerprintsFromPublicKeyFiles(Iterable<String> contents) => {
  for (final text in contents)
    for (final line in const LineSplitter().convert(text))
      ?sshFingerprintFromPublicKeyLine(line),
};

/// Reads the host key a server presents, without signing in: the handshake is
/// abandoned as soon as the key arrives. Null when the server cannot be
/// reached or offers no key in time.
Future<String?> probeSshHostKey(String host, int port) async {
  SSHSocket? socket;
  SSHClient? client;
  String? presented;
  try {
    socket = await SSHSocket.connect(
      host,
      port,
      timeout: const Duration(seconds: 8),
    );
    client = SSHClient(
      socket,
      username: 'ares-host-key-probe',
      onVerifyHostKey: (type, bytes) {
        presented = ascii.decode(bytes, allowInvalid: true);
        return false; // never authenticate on the probe
      },
    );
    await client.authenticated.timeout(const Duration(seconds: 10));
  } catch (_) {
    // Expected: the probe rejects the key on purpose.
  } finally {
    client?.close();
    socket?.destroy();
  }
  final value = presented;
  return value != null && sshFingerprintPattern.hasMatch(value) ? value : null;
}

/// Host keys the user approved on this device, by `host:port`. Fingerprints
/// are public; nothing secret is stored.
class SshHostPinStore {
  const SshHostPinStore();
  static const _key = 'ssh_trusted_host_keys_v1';

  static String _id(String host, int port) =>
      '${host.trim().toLowerCase()}:$port';

  Future<String?> read(String host, int port) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw);
      final value = map is Map ? map[_id(host, port)] : null;
      return value is String && sshFingerprintPattern.hasMatch(value)
          ? value
          : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> remember(String host, int port, String fingerprint) async {
    if (!sshFingerprintPattern.hasMatch(fingerprint)) return;
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> map = {};
    try {
      final decoded = jsonDecode(prefs.getString(_key) ?? '{}');
      if (decoded is Map<String, dynamic>) map = decoded;
    } on FormatException {
      map = {};
    }
    map[_id(host, port)] = fingerprint;
    await prefs.setString(_key, jsonEncode(map));
  }
}

enum HostKeySource { manual, gateway, remembered, firstUse }

sealed class HostKeyResolution {
  const HostKeyResolution();
}

/// Use [fingerprint]; the real connection still refuses any other key.
final class HostKeyTrusted extends HostKeyResolution {
  const HostKeyTrusted(this.fingerprint, this.source);
  final String fingerprint;
  final HostKeySource source;
}

/// First connection and the gateway could not vouch: ask the user once.
final class HostKeyNeedsConfirmation extends HostKeyResolution {
  const HostKeyNeedsConfirmation(this.fingerprint);
  final String fingerprint;
}

/// The server presented a key the gateway does not report, or a key other than
/// the one approved earlier. Never continue.
final class HostKeyMismatch extends HostKeyResolution {
  const HostKeyMismatch(this.presented, {required this.againstGateway});
  final String presented;
  final bool againstGateway;
}

/// The server could not be reached to read its key.
final class HostKeyUnreachable extends HostKeyResolution {
  const HostKeyUnreachable();
}

typedef HostKeyProbe = Future<String?> Function(String host, int port);
typedef GatewayHostKeysLoader = Future<Set<String>> Function();

/// Decides which host key to pin without asking the user for a fingerprint.
///
/// 1. A fingerprint the user typed wins (checked strictly on connect).
/// 2. Otherwise the server's presented key must be one the signed-in gateway
///    reports for its own machine ([gatewayKeys]; only offered when the SSH
///    host is the gateway host).
/// 3. When the gateway cannot report keys, a key approved earlier on this
///    device must match; a first connection asks the user once.
@immutable
class HostKeyResolver {
  const HostKeyResolver({
    this.probe = probeSshHostKey,
    this.store = const SshHostPinStore(),
  });
  final HostKeyProbe probe;
  final SshHostPinStore store;

  Future<HostKeyResolution> resolve({
    required String host,
    required int port,
    required String manualFingerprint,
    GatewayHostKeysLoader? gatewayKeys,
  }) async {
    final manual = manualFingerprint.trim();
    if (manual.isNotEmpty) return HostKeyTrusted(manual, HostKeySource.manual);
    final presented = await probe(host, port);
    if (presented == null) return const HostKeyUnreachable();
    Set<String> reported = const {};
    if (gatewayKeys != null) {
      try {
        reported = await gatewayKeys();
      } catch (_) {
        reported = const {};
      }
    }
    if (reported.isNotEmpty) {
      if (!reported.contains(presented)) {
        return HostKeyMismatch(presented, againstGateway: true);
      }
      await store.remember(host, port, presented);
      return HostKeyTrusted(presented, HostKeySource.gateway);
    }
    final remembered = await store.read(host, port);
    if (remembered != null) {
      return remembered == presented
          ? HostKeyTrusted(presented, HostKeySource.remembered)
          : HostKeyMismatch(presented, againstGateway: false);
    }
    return HostKeyNeedsConfirmation(presented);
  }
}
