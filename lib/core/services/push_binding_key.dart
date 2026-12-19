import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the per-install binding key lives.
abstract class PushBindingKeyStore {
  Future<String?> read();
  Future<void> write(String value);
}

/// The platform secure store (Keychain / Android Keystore).
class SecurePushBindingKeyStore implements PushBindingKeyStore {
  SecurePushBindingKeyStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(
              resetOnError: false,
              migrateWithBackup: true,
              storageNamespace: 'hermes_android_push_binding',
            ),
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  static const _name = 'push_binding_key_v2';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _name);

  @override
  Future<void> write(String value) => _storage.write(key: _name, value: value);
}

/// The random per-install key that [MobilePushService.binding] signs with.
///
/// [ensure] loads it (or creates and stores it) once at startup, before any
/// connection is used. Until then, or when the secure store fails, a random
/// key for this run only is used: bindings still agree within the run, and
/// anything persisted under it fails closed after a restart. The key is
/// never logged or exported.
abstract final class PushBindingKey {
  static const _bytes = 32;
  static Uint8List? _key;
  static bool _durable = false;
  static Future<void>? _loading;

  /// The key for this run.
  static Uint8List get current => _key ??= _random();

  /// Whether [current] came from (or was saved to) the secure store.
  static bool get durable => _durable;

  static Future<void> ensure({PushBindingKeyStore? store}) {
    if (_durable) return Future.value();
    return _loading ??= _load(
      store ?? SecurePushBindingKeyStore(),
    ).whenComplete(() => _loading = null);
  }

  static Future<void> _load(PushBindingKeyStore store) async {
    try {
      final saved = _decode(await store.read());
      if (saved != null) {
        _key = saved;
        _durable = true;
        return;
      }
      final fresh = _random();
      await store.write(base64Encode(fresh));
      // Keep what the store holds: a concurrent writer may have won.
      final stored = _decode(await store.read());
      if (stored == null) return;
      _key = stored;
      _durable = true;
    } catch (_) {
      // The secure store is unavailable: keep this run's key. Persisted
      // bindings then fail closed after a restart instead of trusting an
      // unkeyed value.
    }
  }

  static Uint8List? _decode(String? value) {
    if (value == null) return null;
    try {
      final bytes = base64Decode(value);
      return bytes.length == _bytes ? bytes : null;
    } on FormatException {
      return null;
    }
  }

  static Uint8List _random() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(_bytes, (_) => random.nextInt(256)),
    );
  }

  @visibleForTesting
  static void debugReset() {
    _key = null;
    _durable = false;
    _loading = null;
  }
}
