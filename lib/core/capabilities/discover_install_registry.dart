import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'discover_models.dart';

/// Thrown when durable local install state cannot be persisted before dispatch.
class DiscoverInstallPersistenceException implements Exception {
  const DiscoverInstallPersistenceException([
    this.message =
        'Could not persist pending install state on this device; install aborted before sending.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Owner-scoped durable storage for pending, spawned, uncertain, and failed
/// Discover installs.
abstract class DiscoverInstallRegistryStore {
  Future<Map<String, DiscoverInstallRecord>> loadForOwner(String ownerKey);
  Future<void> put(String ownerKey, DiscoverInstallRecord record);
  Future<void> remove(String ownerKey, String keyId);
}

/// Default [SharedPreferences]-backed durable registry, serialized across
/// concurrent async operations and failing closed on write failures.
class SharedPreferencesDiscoverInstallStore
    implements DiscoverInstallRegistryStore {
  SharedPreferencesDiscoverInstallStore({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance;

  static const String storageKey = 'discover_install_registry_v1';

  final Future<SharedPreferences> Function() _preferencesProvider;
  static Future<void>? _tail;

  Future<T> _serialized<T>(Future<T> Function(SharedPreferences prefs) action) {
    Future<T> perform() async {
      final SharedPreferences prefs;
      try {
        prefs = await _preferencesProvider();
      } catch (error) {
        throw DiscoverInstallPersistenceException(
          'Local install registry unavailable: $error',
        );
      }
      return action(prefs);
    }

    final previous = _tail;
    final flight = previous == null
        ? perform()
        : previous.then((_) => perform());
    final tail = flight.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _tail = tail;
    tail.whenComplete(() {
      if (identical(_tail, tail)) _tail = null;
    }).ignore();
    return flight;
  }

  Map<String, dynamic> _decodeRoot(SharedPreferences prefs) {
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic>
          ? Map<String, dynamic>.from(decoded)
          : decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<void> _saveRoot(
    SharedPreferences prefs,
    Map<String, dynamic> root,
  ) async {
    final bool ok;
    try {
      ok = await prefs.setString(storageKey, jsonEncode(root));
    } catch (error) {
      throw DiscoverInstallPersistenceException(
        'Failed to persist pending install state: $error',
      );
    }
    if (!ok) {
      throw const DiscoverInstallPersistenceException();
    }
  }

  @override
  Future<Map<String, DiscoverInstallRecord>> loadForOwner(String ownerKey) {
    return _serialized((prefs) async {
      final root = _decodeRoot(prefs);
      final bucket = root[ownerKey];
      if (bucket is! Map) return <String, DiscoverInstallRecord>{};
      final out = <String, DiscoverInstallRecord>{};
      for (final entry in bucket.entries) {
        if (entry.value is Map) {
          final record = DiscoverInstallRecord.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (record.keyId.isNotEmpty) {
            out[record.keyId] = record;
          }
        }
      }
      return out;
    });
  }

  @override
  Future<void> put(String ownerKey, DiscoverInstallRecord record) {
    return _serialized((prefs) async {
      final root = _decodeRoot(prefs);
      final rawBucket = root[ownerKey];
      final bucket = rawBucket is Map
          ? Map<String, dynamic>.from(rawBucket)
          : <String, dynamic>{};
      bucket[record.keyId] = record.toJson();
      if (record.kind == 'operation') {
        const terminal = {
          'completed',
          'needsSetup',
          'restartRequired',
          'failed',
        };
        final history =
            bucket.entries
                .where(
                  (entry) =>
                      entry.value is Map &&
                      (entry.value as Map)['kind'] == 'operation' &&
                      terminal.contains((entry.value as Map)['status']),
                )
                .toList()
              ..sort(
                (a, b) => (((a.value as Map)['updatedAtMs'] as num?) ?? 0)
                    .compareTo(((b.value as Map)['updatedAtMs'] as num?) ?? 0),
              );
        for (final entry in history.take(
          history.length > 32 ? history.length - 32 : 0,
        )) {
          bucket.remove(entry.key);
        }
      }
      root[ownerKey] = bucket;
      await _saveRoot(prefs, root);
    });
  }

  @override
  Future<void> remove(String ownerKey, String keyId) {
    return _serialized((prefs) async {
      final root = _decodeRoot(prefs);
      final rawBucket = root[ownerKey];
      if (rawBucket is! Map) return;
      final bucket = Map<String, dynamic>.from(rawBucket);
      if (!bucket.containsKey(keyId)) return;
      bucket.remove(keyId);
      if (bucket.isEmpty) {
        root.remove(ownerKey);
      } else {
        root[ownerKey] = bucket;
      }
      await _saveRoot(prefs, root);
    });
  }
}

/// In-memory [DiscoverInstallRegistryStore] for unit tests or ephemeral
/// fallback when testing failing stores.
class InMemoryDiscoverInstallStore implements DiscoverInstallRegistryStore {
  final Map<String, Map<String, DiscoverInstallRecord>> _owners = {};

  @override
  Future<Map<String, DiscoverInstallRecord>> loadForOwner(
    String ownerKey,
  ) async =>
      Map<String, DiscoverInstallRecord>.from(_owners[ownerKey] ?? const {});

  @override
  Future<void> put(String ownerKey, DiscoverInstallRecord record) async {
    (_owners[ownerKey] ??= {})[record.keyId] = record;
  }

  @override
  Future<void> remove(String ownerKey, String keyId) async {
    _owners[ownerKey]?.remove(keyId);
  }
}
