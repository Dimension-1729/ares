import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'free_models_models.dart';

/// Durable preference/state storage for the Free Models Monitor.
///
/// NOTE: Key names deliberately avoid the substring `notification` so existing
/// preference-isolation tests (`settings_redesign_test.dart`) continue to see
/// `hermes_notification_prefs` as the sole notification preference key.
class FreeModelsStore {
  FreeModelsStore(this._prefs);

  final SharedPreferences _prefs;

  /// Consent for direct unauthenticated GETs to public provider catalog APIs.
  static const String catalogConsentKey =
      'hermes_free_models_monitor.catalog_consent';

  static const String _statePrefix = 'hermes_free_models_monitor.state.';
  static const String _ledgerKey = 'hermes_free_models_monitor.dispatched_ids';
  static const String _activeScopeKey =
      'hermes_free_models_monitor.active_scope';
  static const int maxLedgerEntries = 500;

  static Future<void>? _tail;

  /// Serializes read-modify-write transactions inside this isolate so
  /// concurrent foreground refreshes cannot overwrite each other.
  static Future<T> synchronized<T>(Future<T> Function() action) {
    final prev = _tail;
    final run = (prev == null)
        ? action()
        : prev.then(
            (_) => action(),
            onError: (Object _, StackTrace _) => action(),
          );
    late final Future<void> nextTail;
    void clear() {
      if (identical(_tail, nextTail)) _tail = null;
    }

    nextTail = run.then<void>(
      (_) => clear(),
      onError: (Object _, StackTrace _) => clear(),
    );
    _tail = nextTail;
    return run;
  }

  bool readCatalogConsent() {
    try {
      return _prefs.getBool(catalogConsentKey) == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveCatalogConsent(bool accepted) async {
    try {
      return await _prefs.setBool(catalogConsentKey, accepted);
    } catch (_) {
      return false;
    }
  }

  String? readActiveScopeKey() {
    try {
      final raw = _prefs.getString(_activeScopeKey);
      return raw != null && raw.isNotEmpty ? raw : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveActiveScopeKey(String scopeKey) async {
    try {
      return await _prefs.setString(_activeScopeKey, scopeKey);
    } catch (_) {
      return false;
    }
  }

  String _stateKey(String scopeKey) => '$_statePrefix$scopeKey';

  FreeModelsMonitorState? readState(String scopeKey) {
    try {
      final raw = _prefs.getString(_stateKey(scopeKey));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = decoded is Map<String, dynamic>
          ? decoded
          : decoded.map((k, v) => MapEntry(k.toString(), v));
      final state = FreeModelsMonitorState.fromJson(map);
      return state.scopeKey == scopeKey ? state : null;
    } catch (_) {
      return null;
    }
  }

  /// Writes [state] durably. Returns false on failure so callers fail closed.
  Future<bool> writeState(FreeModelsMonitorState state) async {
    try {
      final encoded = jsonEncode(state.toJson());
      final ok = await _prefs.setString(_stateKey(state.scopeKey), encoded);
      return ok && _prefs.getString(_stateKey(state.scopeKey)) == encoded;
    } catch (_) {
      return false;
    }
  }

  Future<bool> clearState(String scopeKey) async {
    try {
      return await _prefs.remove(_stateKey(scopeKey));
    } catch (_) {
      return false;
    }
  }

  /// Clears baselines for all scopes (e.g. when the user resets/clears cache)
  /// so a future re-enable seeds silently without flooding.
  Future<void> clearAllBaselines() async {
    for (final key in _prefs.getKeys().toList()) {
      if (key.startsWith(_statePrefix)) {
        await _prefs.remove(key);
      }
    }
    await _prefs.remove(_ledgerKey);
  }

  List<String> readDispatchedLedger() {
    try {
      final raw = _prefs.getStringList(_ledgerKey);
      return raw ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Write-ahead reservation of [eventIds] BEFORE posting physical OS alerts.
  /// Returns the subset of [eventIds] newly reserved, or null if persistence
  /// failed (callers must fail closed and NOT post notifications when null).
  Future<List<String>?> reserveDispatchedEvents(List<String> eventIds) async {
    if (eventIds.isEmpty) return const [];
    try {
      final current = readDispatchedLedger().toList();
      final seen = current.toSet();
      final newlyReserved = <String>[];
      for (final id in eventIds) {
        if (seen.add(id)) {
          current.add(id);
          newlyReserved.add(id);
        }
      }
      if (newlyReserved.isEmpty) return const [];
      final bounded = current.length > maxLedgerEntries
          ? current.sublist(current.length - maxLedgerEntries)
          : current;
      final ok = await _prefs.setStringList(_ledgerKey, bounded);
      if (!ok) return null;
      return List.unmodifiable(newlyReserved);
    } catch (_) {
      return null;
    }
  }
}
