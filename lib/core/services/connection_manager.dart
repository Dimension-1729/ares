// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';
import 'dart:math' show Random;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/client_certificate.dart';
import '../models/connection.dart';
import '../models/session.dart';
import '../models/provider_oauth.dart';
import '../models/fallback_config.dart';
import '../utils/android_prompt_context.dart';
import '../utils/platform_capabilities.dart' show isWindowsPlatform;
import 'credential_store.dart';
import 'windows_toast_ledger.dart';
import 'client_certificate_service.dart';
import 'composer_draft_store.dart';
import 'connection_mutation_barrier.dart';
import 'dashboard_api_client.dart';
import 'desktop_gateway_client.dart';
import 'hermes_sign_in.dart';
import 'tls_client_factory.dart';
import 'main_model_route.dart';
import 'gateway_headers.dart';
import 'server_profile_switcher.dart';
import 'tailnet_runtime.dart';
import 'tailnet_settings.dart';

// Re-export for convenience
export '../models/connection.dart';
export '../models/session.dart';
export 'credential_store.dart';

part 'profile_dashboard_transport.dart';
part 'host_dashboard_transport.dart';
part 'host_terminal_socket.dart';
part 'kanban_dashboard_transport.dart';
part 'browser_view_dashboard_transport.dart';
part 'genui_dashboard_transport.dart';

/// The API server answered `session_not_found` for this exact stored id.
class SessionNotFoundException implements Exception {
  final String sessionId;

  const SessionNotFoundException(this.sessionId);

  @override
  String toString() => 'Session not found: $sessionId';
}

/// The gateway predates synced chat pins and rejected the `pinned` field.
class SyncedPinsUnsupportedException implements Exception {
  const SyncedPinsUnsupportedException();

  @override
  String toString() =>
      'This Hermes server does not support synced pins. Update Hermes to '
      'pin chats.';
}

class _ConnectionCredentials {
  final String apiKey;
  final String? dashboardPassword;

  /// Password for an encrypted PEM client key. Persisted here (the platform
  /// secure store) rather than in the connection metadata preferences.
  /// Deployment session token for the dashboard transport. Same contract as
  /// [dashboardPassword]: never stored in plaintext metadata.
  final String? deploymentToken;

  /// Validated per-connection HTTP headers for the gateway. Never stored in
  /// plaintext metadata.
  final Map<String, String> customHeaders;

  final String? clientKeyPassword;

  const _ConnectionCredentials({
    required this.apiKey,
    required this.dashboardPassword,
    this.clientKeyPassword,
    this.deploymentToken,
    this.customHeaders = const <String, String>{},
  });

  bool get isEmpty =>
      apiKey.isEmpty &&
      dashboardPassword == null &&
      clientKeyPassword == null &&
      deploymentToken == null &&
      customHeaders.isEmpty;

  String encode() => jsonEncode(<String, Object?>{
    if (apiKey.isNotEmpty) 'api_key': apiKey,
    'dashboard_password': ?dashboardPassword,
    'client_key_password': ?clientKeyPassword,
    'deployment_token': ?deploymentToken,
    if (customHeaders.isNotEmpty) 'custom_headers': customHeaders,
  });

  static _ConnectionCredentials decode(String encoded) {
    try {
      final map = jsonDecode(encoded) as Map<String, dynamic>;
      final apiKey = map['api_key'];
      final dashboardPassword = map['dashboard_password'];
      final clientKeyPassword = map['client_key_password'];
      final deploymentToken = map['deployment_token'];
      final customHeaders = map['custom_headers'];
      if (apiKey != null && apiKey is! String ||
          dashboardPassword != null && dashboardPassword is! String ||
          clientKeyPassword != null && clientKeyPassword is! String ||
          deploymentToken != null && deploymentToken is! String) {
        throw const FormatException();
      }
      if (customHeaders != null && customHeaders is! Map) {
        throw const FormatException();
      }
      final headers = <String, String>{};
      if (customHeaders != null) {
        for (final entry in (customHeaders as Map).entries) {
          final key = entry.key;
          final value = entry.value;
          if (key is! String || value is! String) {
            throw const FormatException();
          }
          // Normalize on read too: defense in depth. Never repair.
          headers.addAll(normalizeRemoteHeaders({key: value}));
        }
      }
      final password = (dashboardPassword as String?)?.trim();
      final token = (deploymentToken as String?)?.trim();
      return _ConnectionCredentials(
        apiKey: (apiKey as String?) ?? '',
        dashboardPassword: password == null || password.isEmpty
            ? null
            : password,
        clientKeyPassword: clientKeyPassword as String?,
        deploymentToken: token == null || token.isEmpty ? null : token,
        customHeaders: headers,
      );
    } catch (_) {
      throw const CredentialStorageException(
        'Stored connection credentials could not be read safely.',
      );
    }
  }

  static _ConnectionCredentials fromConnection(SavedConnection connection) {
    final password = connection.dashboardPassword?.trim();
    final token = connection.deploymentToken?.trim();

    return _ConnectionCredentials(
      apiKey: connection.apiKey,
      dashboardPassword: password == null || password.isEmpty ? null : password,
      clientKeyPassword: connection.clientCertificate?.privateKeyPassword,
      deploymentToken: token == null || token.isEmpty ? null : token,
      customHeaders: normalizeRemoteHeaders(connection.customHeaders),
    );
  }
}

/// Manages non-secret connection metadata in SharedPreferences and credentials
/// in a platform secure store.
class ConnectionManager {
  static const String _key = 'saved_connections';
  static const String _credentialKeyPrefix = 'connection_credentials_v1.';

  /// Stable on-device installation/account id independent of ephemeral port,
  /// model reload, or worker restart. Never assignable via remote login or import.
  static const String localDeviceConnectionId = 'local-device-hermes';
  static const Uuid _uuid = Uuid();
  static final CredentialStore _sharedCredentialStore =
      FlutterSecureCredentialStore();
  static const _pushChannel = MethodChannel(
    'com.hermesagent.hermes_android/mobile_push',
  );
  // Only finished transactions enter this outbox. An uncertain END reply must
  // stay retryable by a replacement manager, not strand this native lease until
  // process death. Retrying END never restores consent or releases a sibling.
  static final _pendingPushMutationEnds = <String, Map<String, dynamic>>{};
  // saved_connections is one physical value across managers/store wrappers.
  // Share ownership before reading a baseline, never secrets between stores.
  static Future<void>? _savedListTail;

  final SharedPreferences prefs;
  final CredentialStore _credentialStore;
  final bool _nativePushSupported;
  final ClientCertificateFileStore _certificateFiles;
  late final TailnetSettingsStore _tailnetSettings = TailnetSettingsStore(
    _credentialStore,
  );
  List<String>? _cachedRawList;
  List<String?>? _cachedRawCredentials;
  List<SavedConnection>? _cachedConnections;

  static bool _sameStrings(List<String> a, List<String>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameNullableStrings(List<String?> a, List<String?>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  ConnectionManager(
    this.prefs, {
    CredentialStore? credentialStore,
    ClientCertificateFileStore? certificateFiles,
    bool? nativePushSupported,
  }) : _credentialStore = credentialStore ?? _sharedCredentialStore,
       _certificateFiles = certificateFiles ?? ClientCertificateService(),
       _nativePushSupported =
           nativePushSupported ?? (!kIsWeb && Platform.isAndroid);

  static Future<ConnectionManager> create(
    SharedPreferences prefs, {
    CredentialStore? credentialStore,
    ClientCertificateFileStore? certificateFiles,
  }) async {
    final manager = ConnectionManager(
      prefs,
      credentialStore: credentialStore,
      certificateFiles: certificateFiles,
    );
    await manager.initialize();
    return manager;
  }

  /// Migrates legacy plaintext credentials before the first UI is rendered.
  ///
  /// Every legacy credential bundle is written and read back first. The
  /// SharedPreferences list is sanitized only after all read-backs match, so a
  /// partial secure-store failure leaves every legacy profile retryable.
  Future<void> initialize() => _withSavedListTransaction([], () async {
    // Removed unsupported Portal key entry. Delete without reading its value;
    // never migrate an unused credential or claim it configured the server.
    // Delete unconditionally so a failed plugin write (which may optimistically
    // evict its cache) is retried on the next initialization as well.
    if (!await prefs.remove('nous_api_key')) {
      throw StateError('Could not remove obsolete Portal preference');
    }
    final maps = _readConnectionMaps();
    final connections = _connectionsFromMaps(maps);
    final hasLegacyFields = maps.any(
      (map) =>
          map.containsKey('api_key') ||
          map.containsKey('dashboard_password') ||
          _hasLegacyCertificatePassword(map),
    );

    Future<void> migrateAndHydrate() async {
      try {
        for (final connection in connections) {
          final legacy = _ConnectionCredentials.fromConnection(connection);
          if (!legacy.isEmpty) {
            // An earlier release already moved API/dashboard credentials into the
            // secure store while leaving only the PEM password in preferences.
            // Secure values win over stale legacy fields on a migration retry.
            final encoded = await _credentialStore.read(
              _credentialKey(connection.id),
            );
            final existing = encoded == null
                ? const _ConnectionCredentials(
                    apiKey: '',
                    dashboardPassword: null,
                  )
                : _ConnectionCredentials.decode(encoded);
            await _writeAndVerifyCredentials(
              connection.id,
              _ConnectionCredentials(
                apiKey: existing.apiKey.isEmpty
                    ? legacy.apiKey
                    : existing.apiKey,
                dashboardPassword:
                    existing.dashboardPassword ?? legacy.dashboardPassword,
                clientKeyPassword:
                    existing.clientKeyPassword ?? legacy.clientKeyPassword,
              ),
            );
          }
        }

        for (final connection in connections) {
          final encoded = await _credentialStore.read(
            _credentialKey(connection.id),
          );
          if (encoded != null) {
            _ConnectionCredentials.decode(encoded);
          }
        }

        if (hasLegacyFields) {
          await _saveAll(connections);
        }
      } on CredentialStorageException {
        rethrow;
      } catch (_) {
        throw const CredentialStorageException(
          'Connection credentials could not be migrated safely.',
        );
      }
    }

    if (hasLegacyFields) {
      await _withConnectionMutation(
        connections.map((c) => c.id),
        migrateAndHydrate,
      );
    } else {
      await migrateAndHydrate();
    }
  });

  /// Synchronous UI projection. Credentials are only as fresh as this store's
  /// last read-back. Fleet startup uses [readFleetConnection] instead.
  List<SavedConnection> getConnections() {
    final raw = prefs.getStringList(_key) ?? const <String>[];
    final cached = _cachedConnections;
    if (cached != null && _sameStrings(raw, _cachedRawList)) {
      final creds = [
        for (final connection in cached)
          _credentialStore.readCached(_credentialKey(connection.id)),
      ];
      if (_sameNullableStrings(creds, _cachedRawCredentials)) {
        return List<SavedConnection>.of(cached);
      }
    }
    final maps = _readConnectionMaps();
    final connections = _connectionsFromMaps(
      maps,
    ).map(_hydrateFromCachedCredentials).toList();
    _cachedRawList = List<String>.of(raw);
    _cachedRawCredentials = [
      for (final connection in connections)
        _credentialStore.readCached(_credentialKey(connection.id)),
    ];
    _cachedConnections = List<SavedConnection>.unmodifiable(connections);
    return connections;
  }

  Future<SavedConnection?> readFleetConnection(String id) =>
      _withSavedListTransaction([], () async {
        final c = _connectionsFromMaps(
          _readConnectionMaps(),
        ).where((c) => c.id == id).singleOrNull;
        if (c == null) return null;
        final encoded = await _readEncodedCredentials(id);
        return encoded == null
            ? c
            : _applyCredentials(c, _ConnectionCredentials.decode(encoded));
      });

  Future<void> setFleetReconnect(String id, Object? epoch, bool enabled) =>
      _withSavedListTransaction([], () async {
        if (!ConnectionMutationBarrier.isCurrent(id, epoch)) {
          throw StateError('Fleet account changed');
        }
        final list = _connectionsFromMaps(_readConnectionMaps());
        final i = list.indexWhere((c) => c.id == id);
        if (i < 0) throw StateError('Fleet account removed');
        list[i] = list[i].copyWith(fleetReconnect: enabled);
        await _saveAll(list);
      });

  /// Returns every saved connection with its secrets read back from the secure
  /// store, rather than from the in-memory cache used by [getConnections].
  ///
  /// Config export needs this: a freshly launched app has an empty credential
  /// cache, so [getConnections] alone would hand back connections with blank
  /// API keys and silently produce a useless backup.
  Future<List<SavedConnection>> loadConnectionsWithSecrets() =>
      _withSavedListTransaction([], _loadConnectionsWithSecrets);

  Future<List<SavedConnection>> _loadConnectionsWithSecrets() async {
    final connections = _connectionsFromMaps(_readConnectionMaps());
    final hydrated = <SavedConnection>[];
    for (final connection in connections) {
      final encoded = await _readEncodedCredentials(connection.id);
      if (encoded == null) {
        hydrated.add(connection);
        continue;
      }
      final credentials = _ConnectionCredentials.decode(encoded);
      hydrated.add(_applyCredentials(connection, credentials));
    }
    return hydrated;
  }

  /// Tailscale settings share the credential store, so a failed read is a
  /// credential read failure: never let a raw provider error escape.
  Future<String?> _snapshotTailnetForRestore(String connectionId) async {
    try {
      return await _tailnetSettings.snapshotForRestore(connectionId);
    } catch (_) {
      throw const CredentialStorageException(
        'Connection credentials could not be read safely.',
      );
    }
  }

  Future<String?> _readEncodedCredentials(String connectionId) async {
    try {
      return await _credentialStore.read(_credentialKey(connectionId));
    } catch (_) {
      // Provider errors may contain secrets; never attach them or use the cache.
      throw const CredentialStorageException(
        'Connection credentials could not be read safely.',
      );
    }
  }

  /// Refresh this store's cache without waiting for unrelated transactions.
  /// Push must not mistake another wrapper's cold cache for revoked consent.
  /// Callers fence the asynchronous read with the per-ID mutation epoch.
  Future<void> refreshConnectionCredentials(String id) async {
    try {
      final encoded = await _credentialStore.read(_credentialKey(id));
      if (encoded != null) _ConnectionCredentials.decode(encoded);
    } catch (_) {
      throw const CredentialStorageException(
        'Connection credentials could not be read safely.',
      );
    }
  }

  /// After native engine recovery, refresh metadata as well as secrets before
  /// granting fresh push consent. A surviving isolate's owned list transaction
  /// already protects its metadata projection; do not wait behind an unrelated
  /// held mutation or reload over that transaction's optimistic cache.
  Future<void> refreshMobilePushBinding(String id) {
    if (_savedListTail != null) return refreshConnectionCredentials(id);
    return _withSavedListTransaction(
      [],
      () => refreshConnectionCredentials(id),
    );
  }

  /// Exact persisted metadata shape for native admission. Re-serializing the
  /// model would add defaults absent in older saved lists. Never copy secrets.
  Map<String, dynamic>? mobilePushConsentMetadata(String id) {
    final rows = _readConnectionMaps().where((row) => row['id'] == id).toList();
    if (rows.length != 1) return null;
    return Map<String, dynamic>.unmodifiable(
      Map<String, dynamic>.from(rows.single)
        ..remove('api_key')
        ..remove('dashboard_password'),
    );
  }

  // Only this manager can commit/discard IDs it staged. No SavedConnection
  // metadata is published before native enrollment and gateway authentication.
  final Map<String, GatewayUrl> _tailnetBootstraps = {};

  Future<SavedConnection> stageTailnetBootstrap(
    GatewayUrl url,
    TailnetConnectionSettings settings, {
    required String authKey,
    required bool Function() isCurrent,
  }) async {
    if (!settings.enabled || !isCurrent()) {
      throw StateError('Bootstrap expired');
    }
    final id = 'tailnet-${_uuid.v4()}';
    final connection = SavedConnection(
      id: id,
      label: url.host,
      host: url.host,
      port: url.port,
      apiKey: '',
      useHttps: url.isHttps,
      singleLogin: true,
      signInMethod: 'none',
      desktopGatewayUrl: url.value,
      dashboardPortOverride: url.port,
      dashboardPrefix: url.pathPrefix.isEmpty ? null : url.pathPrefix,
      tailnetEnabled: true,
    );
    await _withSavedListTransaction([], () async {
      if (!isCurrent() ||
          getConnections().any(
            (c) =>
                GatewayUrl.tryParse(
                  c.desktopGatewayUrl ?? c.baseUrl,
                )?.canonical ==
                url.canonical,
          )) {
        throw StateError('Gateway already exists or bootstrap expired');
      }
      _tailnetBootstraps[id] = url;
      try {
        await _tailnetSettings.write(id, settings, authKey: authKey);
        if (!isCurrent()) throw StateError('Bootstrap expired');
      } catch (_) {
        _tailnetBootstraps.remove(id);
        await _tailnetSettings.clear(id);
        rethrow;
      }
    });
    return connection;
  }

  bool tailnetBootstrapCommitted(String id) =>
      !_tailnetBootstraps.containsKey(id) &&
      getConnections().any((c) => c.id == id);

  Future<void> clearTailnetBootstrapKey(String id) =>
      _withSavedListTransaction([], () async {
        if (!_tailnetBootstraps.containsKey(id)) {
          throw StateError('Bootstrap expired');
        }
        final stored = await _tailnetSettings.read(id);
        await _tailnetSettings.write(id, stored.settings, clearAuthKey: true);
        if (!_tailnetBootstraps.containsKey(id)) {
          await _tailnetSettings.clear(id);
          throw StateError('Bootstrap expired');
        }
      });

  Future<void> discardTailnetBootstrap(String id) async {
    // Revoke before waiting behind a held commit/secure write.
    if (_tailnetBootstraps.remove(id) == null) return;
    await _withSavedListTransaction([], () async {
      if (!getConnections().any((c) => c.id == id)) {
        await _tailnetSettings.clear(id);
      }
    });
  }

  Future<TailnetStoredSettings> readTailnetSettings(String connectionId) =>
      _tailnetSettings.read(connectionId);

  Future<SavedConnection> updateTailnetConfiguration(
    String connectionId,
    TailnetConnectionSettings settings, {
    String? authKey,
    bool clearAuthKey = false,
  }) async {
    await _withSavedListTransaction([connectionId], () async {
      final list = _connectionsFromMaps(_readConnectionMaps());
      final index = list.indexWhere(
        (connection) => connection.id == connectionId,
      );
      if (index < 0) throw StateError('Connection not found');
      final previous = list[index];
      if (settings.enabled) {
        final reason = TailnetRuntime.unsupportedReason(previous);
        if (reason != null) throw StateError(reason);
        if (!TailnetRuntime.instance.nativeSupportPresent) {
          throw StateError('Embedded Tailscale native support is unavailable');
        }
      }
      final previousRaw = await _tailnetSettings.snapshotForRestore(
        connectionId,
      );
      final previousMetadata = prefs.getStringList(_key);
      list[index] = previous.copyWith(tailnetEnabled: settings.enabled);
      await _withConnectionMutation([connectionId], () async {
        try {
          await _tailnetSettings.write(
            connectionId,
            settings,
            authKey: authKey,
            clearAuthKey: clearAuthKey,
          );
          await _saveAll(list);
        } catch (_) {
          var restored = true;
          try {
            await _tailnetSettings.restoreSnapshot(connectionId, previousRaw);
            await _restoreMetadata(previousMetadata);
          } catch (_) {
            restored = false;
          }
          throw CredentialStorageException(
            restored
                ? 'Embedded Tailscale settings could not be saved safely.'
                : 'Embedded Tailscale settings failed and rollback was incomplete.',
          );
        }
      });
    });
    return getConnections().singleWhere(
      (connection) => connection.id == connectionId,
    );
  }

  /// Writes a whole set of connections at once, preserving their ids.
  ///
  /// Every credential bundle is written and verified before the metadata list
  /// is committed, matching the fail-closed contract of the single-connection
  /// paths. When [replaceExisting] is true, connections absent from [incoming]
  /// are removed along with their credentials.
  Future<void> importConnections(
    List<SavedConnection> incoming, {
    required bool replaceExisting,
  }) {
    // A backup is not consent to start a socket on this device, and a remote
    // backup can never create, overwrite, or impersonate the native local-device
    // runtime identity.
    final ordered = [
      for (final c in incoming)
        if (!c.isLocalDevice && c.id != localDeviceConnectionId)
          c.copyWith(fleetReconnect: false, tailnetEnabled: false),
    ];
    return _withSavedListTransaction(ordered.map((c) => c.id), () async {
      final current = await _loadConnectionsWithSecrets();
      final previousMetadata = prefs.getStringList(_key);
      final preservedLocal = current.where((c) => c.isLocalDevice).toList();

      final List<SavedConnection> next;
      final removed = <SavedConnection>[];
      if (replaceExisting) {
        final keep = ordered.map((connection) => connection.id).toSet();
        removed.addAll(
          current.where(
            (connection) =>
                !connection.isLocalDevice && !keep.contains(connection.id),
          ),
        );
        next = <SavedConnection>[...ordered, ...preservedLocal];
      } else {
        final incomingIds = ordered.map((connection) => connection.id).toSet();
        next = <SavedConnection>[
          ...ordered,
          ...current.where(
            (connection) => !incomingIds.contains(connection.id),
          ),
        ];
      }

      await TailnetRuntime.instance.closeForImport(
        [...ordered, ...removed].map((connection) => connection.id).toSet(),
      );
      await _withConnectionMutation(
        [...ordered, ...removed].map((connection) => connection.id),
        () async {
          final previousCredentials = <String, String?>{};
          final previousTailnet = <String, String?>{};
          final attemptedIds = <String>{};
          var metadataAttempted = false;
          // Capture every physical bundle before the first write, including absent
          // entries. Restoring raw bundles preserves all secrets and exact bytes.
          for (final connection in [...ordered, ...removed]) {
            if (previousCredentials.containsKey(connection.id)) continue;
            final encoded = await _readEncodedCredentials(connection.id);
            if (encoded != null) _ConnectionCredentials.decode(encoded);
            previousCredentials[connection.id] = encoded;
            previousTailnet[connection.id] = await _snapshotTailnetForRestore(
              connection.id,
            );
          }
          try {
            for (final connection in [...ordered, ...removed]) {
              await _tailnetSettings.clear(connection.id);
            }
            for (final connection in ordered) {
              attemptedIds.add(
                connection.id,
              ); // a failed ACK may follow a real write
              await _writeAndVerifyCredentials(
                connection.id,
                _ConnectionCredentials.fromConnection(connection),
              );
            }
            for (final connection in removed) {
              attemptedIds.add(connection.id);
              await _writeAndVerifyCredentials(
                connection.id,
                const _ConnectionCredentials(
                  apiKey: '',
                  dashboardPassword: null,
                ),
              );
            }
            metadataAttempted = true;
            await _saveAll(next);
          } catch (_) {
            var restored = true;
            for (final id in attemptedIds.toList().reversed) {
              try {
                await _writeAndVerifyEncodedCredentials(
                  id,
                  previousCredentials[id],
                );
              } catch (_) {
                restored = false;
              }
            }
            for (final id in previousTailnet.keys.toList().reversed) {
              try {
                await _tailnetSettings.restoreSnapshot(id, previousTailnet[id]);
              } catch (_) {
                restored = false;
              }
            }
            if (metadataAttempted) {
              try {
                final saved = previousMetadata == null
                    ? await prefs.remove(_key)
                    : await prefs.setStringList(_key, previousMetadata);
                if (!saved) restored = false;
              } catch (_) {
                restored = false;
              }
            }
            throw CredentialStorageException(
              restored
                  ? 'Connection import could not be saved safely. Previous configuration was preserved.'
                  : 'Connection import failed and the previous configuration could not be fully restored. Retry after checking secure storage.',
            );
          }
        },
      );
      await _deleteUnreferencedCertificates(current, next);
    });
  }

  Future<void> saveConnection(
    String label,
    String host,
    int? port,
    String apiKey, {
    String? gatewayPrefix,
    String? dashboardPrefix,
    bool dashboardProxied = false,
    String? desktopGatewayUrl,
    int? dashboardPort,
    String? dashboardUsername,
    String? dashboardPassword,
    String? gatewayProfile,
    ClientCertificateConfig? clientCertificate,
    String? deploymentToken,
    Map<String, String> customHeaders = const <String, String>{},
  }) => _withSavedListTransaction([], () async {
    final normalized = SavedConnection.normalizeHostAndPort(host, port);
    final profile = gatewayProfile?.trim();
    final deploymentTokenValue =
        deploymentToken == null || deploymentToken.trim().isEmpty
        ? null
        : deploymentToken.trim();
    final headers = normalizeRemoteHeaders(customHeaders);
    final conn = SavedConnection(
      id: _uuid.v4(),
      label: label,
      host: normalized.host,
      port: normalized.port,
      apiKey: apiKey,
      useHttps: normalized.useHttps,
      gatewayPrefix: gatewayPrefix,
      dashboardPrefix: dashboardPrefix,
      dashboardProxied: dashboardProxied,
      desktopGatewayUrl: desktopGatewayUrl?.trim(),
      dashboardPortOverride: dashboardPort,
      dashboardUsername: dashboardUsername,
      dashboardPassword: dashboardPassword,
      gatewayProfile: profile == null || profile.isEmpty ? null : profile,
      clientCertificate: clientCertificate,
      deploymentToken: deploymentTokenValue,
      customHeaders: headers,
    );
    final current = await _loadConnectionsWithSecrets();
    final previousConnections = List<SavedConnection>.of(current);
    current.insert(0, conn);
    await _commitCredentialAndMetadata(
      connectionId: conn.id,
      previousCredentials: const _ConnectionCredentials(
        apiKey: '',
        dashboardPassword: null,
      ),
      nextCredentials: _ConnectionCredentials.fromConnection(conn),
      connections: current,
      previousConnections: previousConnections,
    );
  });

  /// Saves a single-login connection: one dashboard [url] and one sign-in.
  ///
  /// When a connection to the same dashboard already exists it is updated in
  /// place (keeping its id, so chats, drafts and pins stay with it). Returns
  /// the saved connection.
  ///
  /// [username]/[password] are kept for a password sign-in so the app can
  /// re-establish the session cookie without asking again; they live in the
  /// platform secure store like every other credential. A browser sign-in
  /// keeps its bearer tokens in [HermesSignInVault] instead.
  Future<SavedConnection> saveSingleLoginConnection({
    required GatewayUrl url,
    required String signInMethod,
    String? fleetKind,
    String? label,
    String? username,
    String? password,
    String? profile,
    ClientCertificateConfig? clientCertificate,
    bool clearClientCertificate = false,
    String? deploymentToken,
    Map<String, String> customHeaders = const <String, String>{},
    bool clearDeploymentToken = false,
    bool clearCustomHeaders = false,
    String? tailnetBootstrapId,
    bool Function()? isCurrent,
  }) async {
    if (signInMethod == SavedConnection.localDeviceSignInMethod) {
      throw ArgumentError(
        'Use saveLocalDeviceConnection for native on-device Hermes accounts.',
      );
    }
    late SavedConnection saved;
    await _withSavedListTransaction([], () async {
      final current = await _loadConnectionsWithSecrets();
      final previousConnections = List<SavedConnection>.of(current);
      final existingIndex = current.indexWhere(
        (c) =>
            !c.isLocalDevice &&
            c.singleLogin &&
            GatewayUrl.tryParse(c.desktopGatewayUrl ?? '')?.canonical ==
                url.canonical,
      );
      bool currentOwner() =>
          (isCurrent?.call() ?? true) &&
          (tailnetBootstrapId == null ||
              (_tailnetBootstraps[tailnetBootstrapId]?.canonical ==
                      url.canonical &&
                  !getConnections().any(
                    (c) =>
                        c.id != tailnetBootstrapId &&
                        GatewayUrl.tryParse(
                              c.desktopGatewayUrl ?? c.baseUrl,
                            )?.canonical ==
                            url.canonical,
                  ) &&
                  TailnetRuntime.instance.service?.activeConnectionId ==
                      tailnetBootstrapId));
      if (!currentOwner() ||
          (tailnetBootstrapId != null && existingIndex >= 0)) {
        throw StateError('Bootstrap expired or gateway already exists');
      }
      if (tailnetBootstrapId != null) {
        final settings = await _tailnetSettings.read(tailnetBootstrapId);
        final service = TailnetRuntime.instance.service;
        if (!settings.settings.enabled ||
            settings.hasAuthKey ||
            service?.activeConnectionId != tailnetBootstrapId ||
            !currentOwner()) {
          throw StateError('Bootstrap transport is not ready');
        }
      }
      final cleanProfile = profile?.trim();
      final user = username?.trim();
      final pass = password?.trim();
      final cleanToken = deploymentToken?.trim();
      final resolvedHeaders = clearCustomHeaders
          ? const <String, String>{}
          : (customHeaders.isNotEmpty
                ? normalizeRemoteHeaders(customHeaders)
                : (existingIndex >= 0
                      ? current[existingIndex].customHeaders
                      : const <String, String>{}));
      final resolvedToken =
          signInMethod == 'token' && cleanToken != null && cleanToken.isNotEmpty
          ? cleanToken
          : (clearDeploymentToken || signInMethod != 'token'
                ? null
                : (existingIndex >= 0
                      ? current[existingIndex].deploymentToken
                      : null));
      final base = SavedConnection(
        id: existingIndex >= 0
            ? current[existingIndex].id
            : tailnetBootstrapId ?? _uuid.v4(),
        tailnetEnabled:
            tailnetBootstrapId != null ||
            (existingIndex >= 0 && current[existingIndex].tailnetEnabled),
        label: (label?.trim().isNotEmpty ?? false)
            ? label!.trim()
            : existingIndex >= 0
            ? current[existingIndex].label
            : url.host,
        host: url.host,
        port: url.port,
        apiKey: '',
        useHttps: url.isHttps,
        dashboardPrefix: url.pathPrefix.isEmpty ? null : url.pathPrefix,
        desktopGatewayUrl: url.value,
        dashboardPortOverride: url.port,
        dashboardUsername:
            signInMethod == 'password' && user != null && user.isNotEmpty
            ? user
            : null,
        dashboardPassword:
            signInMethod == 'password' && pass != null && pass.isNotEmpty
            ? pass
            : null,
        gatewayProfile: cleanProfile == null || cleanProfile.isEmpty
            ? null
            : cleanProfile,
        clientCertificate: clearClientCertificate
            ? null
            : clientCertificate ??
                  (existingIndex >= 0
                      ? current[existingIndex].clientCertificate
                      : null),
        singleLogin: true,
        signInMethod: signInMethod,
        deploymentToken: resolvedToken,
        customHeaders: resolvedHeaders,
        // Keep Cloud exclusions across a later manual login to the same URL.
        fleetKind:
            existingIndex >= 0 && current[existingIndex].fleetKind == 'cloud'
            ? 'cloud'
            : fleetKind ??
                  (existingIndex >= 0
                      ? current[existingIndex].fleetKind
                      : null),
      );
      if (base.tailnetEnabled &&
          TailnetRuntime.unsupportedReason(base) != null) {
        throw StateError(
          'Sign-in is incompatible with the Tailscale transport',
        );
      }
      final previousCredentials = existingIndex >= 0
          ? _ConnectionCredentials.fromConnection(current[existingIndex])
          : const _ConnectionCredentials(apiKey: '', dashboardPassword: null);
      if (existingIndex >= 0) {
        current[existingIndex] = base;
      } else {
        current.insert(0, base);
      }
      await _commitCredentialAndMetadata(
        connectionId: base.id,
        previousCredentials: previousCredentials,
        nextCredentials: _ConnectionCredentials.fromConnection(base),
        connections: current,
        previousConnections: previousConnections,
        isCurrent: isCurrent == null && tailnetBootstrapId == null
            ? null
            : currentOwner,
        onCommitted: tailnetBootstrapId == null
            ? null
            : () {
                _tailnetBootstraps.remove(tailnetBootstrapId);
              },
      );
      saved = _rebindSavedSnapshot(base);
    });
    return saved;
  }

  /// Creates or updates the single stable on-device Hermes account in place.
  ///
  /// Preserves [localDeviceConnectionId] across ephemeral loopback port and
  /// session-token rotations so chat history, drafts, pins, and remote
  /// accounts remain intact. [sessionToken] is persisted solely in the
  /// platform secure store (never in plaintext SharedPreferences).
  Future<SavedConnection> saveLocalDeviceConnection({
    required int port,
    required String sessionToken,
    String label = 'This device (Local Hermes)',
    bool Function()? isCurrent,
  }) async {
    if (port <= 0 || port > 65535) {
      throw ArgumentError.value(port, 'port', 'Must be a valid TCP port');
    }
    final cleanToken = sessionToken.trim();
    if (cleanToken.isEmpty) {
      throw ArgumentError.value(
        sessionToken,
        'sessionToken',
        'Local session token must be non-empty',
      );
    }
    late SavedConnection saved;
    await _withSavedListTransaction([localDeviceConnectionId], () async {
      final current = await _loadConnectionsWithSecrets();
      final previousConnections = List<SavedConnection>.of(current);
      final existingIndex = current.indexWhere(
        (c) => c.isLocalDevice || c.id == localDeviceConnectionId,
      );
      final existing = existingIndex >= 0 ? current[existingIndex] : null;
      final cleanLabel = label.trim().isEmpty
          ? (existing?.label ?? 'This device (Local Hermes)')
          : label.trim();
      final next = SavedConnection(
        id: existing?.id ?? localDeviceConnectionId,
        label: cleanLabel,
        host: '127.0.0.1',
        port: port,
        apiKey: '',
        useHttps: false,
        desktopGatewayUrl: 'http://127.0.0.1:$port',
        dashboardPortOverride: port,
        singleLogin: true,
        signInMethod: SavedConnection.localDeviceSignInMethod,
        deploymentToken: cleanToken,
      );
      final previousCredentials = existing != null
          ? _ConnectionCredentials.fromConnection(existing)
          : const _ConnectionCredentials(apiKey: '', dashboardPassword: null);
      if (existingIndex >= 0) {
        current[existingIndex] = next;
      } else {
        current.insert(0, next);
      }
      await _commitCredentialAndMetadata(
        connectionId: next.id,
        previousCredentials: previousCredentials,
        nextCredentials: _ConnectionCredentials.fromConnection(next),
        connections: current,
        previousConnections: previousConnections,
        isCurrent: isCurrent,
      );
      saved = _rebindSavedSnapshot(next);
    });
    return saved;
  }

  /// Updates all editable fields on an existing connection while preserving its
  /// id and list position. Empty optional strings clear their saved values.
  Future<void> updateConnection(
    String connId,
    String label,
    String host,
    int? port,
    String apiKey, {
    String? gatewayPrefix,
    String? dashboardPrefix,
    bool dashboardProxied = false,
    String? desktopGatewayUrl,
    int? dashboardPort,
    String? dashboardUsername,
    String? dashboardPassword,
    String? gatewayProfile,
    ClientCertificateConfig? clientCertificate,
    bool clearClientCertificate = false,
    String? deploymentToken,
    Map<String, String> customHeaders = const <String, String>{},
    bool clearDeploymentToken = false,
    bool clearCustomHeaders = false,
  }) => _withSavedListTransaction([connId], () async {
    final current = await _loadConnectionsWithSecrets();
    final idx = current.indexWhere((c) => c.id == connId);
    if (idx < 0) return;

    final previousCredentials = _ConnectionCredentials.fromConnection(
      current[idx],
    );
    final previousConnections = List<SavedConnection>.of(current);

    final normalized = SavedConnection.normalizeHostAndPort(host, port);
    if (current[idx].tailnetEnabled &&
        (current[idx].host != normalized.host ||
            current[idx].port != normalized.port ||
            current[idx].useHttps != normalized.useHttps)) {
      throw StateError(
        'Disable embedded Tailscale before changing the gateway origin',
      );
    }
    final gateway = gatewayPrefix?.trim();
    final dashboard = dashboardPrefix?.trim();
    final dashUser = dashboardUsername?.trim();
    final dashPass = dashboardPassword?.trim();
    final desktopGateway = desktopGatewayUrl?.trim();
    final profile = gatewayProfile?.trim();
    final token = deploymentToken?.trim();
    final hasToken = token != null && token.isNotEmpty;
    final headers = normalizeRemoteHeaders(customHeaders);

    current[idx] = current[idx].copyWith(
      label: label,
      fleetReconnect: false,
      host: normalized.host,
      port: normalized.port,
      apiKey: apiKey,
      useHttps: normalized.useHttps,
      gatewayPrefix: gateway == null || gateway.isEmpty ? null : gateway,
      clearGatewayPrefix: gateway != null && gateway.isEmpty,
      dashboardPrefix: dashboard == null || dashboard.isEmpty
          ? null
          : dashboard,
      clearDashboardPrefix: dashboard != null && dashboard.isEmpty,
      dashboardProxied: dashboardProxied,
      desktopGatewayUrl: desktopGateway == null || desktopGateway.isEmpty
          ? null
          : desktopGateway,
      clearDesktopGatewayUrl: desktopGateway != null && desktopGateway.isEmpty,
      dashboardPortOverride: dashboardPort,
      clearDashboardPort: dashboardPort == null,
      dashboardUsername: dashUser == null || dashUser.isEmpty ? null : dashUser,
      clearDashboardUsername: dashUser != null && dashUser.isEmpty,
      dashboardPassword: dashPass == null || dashPass.isEmpty ? null : dashPass,
      clearDashboardPassword: dashPass != null && dashPass.isEmpty,
      gatewayProfile: profile == null || profile.isEmpty ? null : profile,
      clearGatewayProfile: profile != null && profile.isEmpty,
      clientCertificate: clientCertificate,
      clearClientCertificate: clearClientCertificate,
      deploymentToken: hasToken ? token : null,
      clearDeploymentToken:
          clearDeploymentToken || (token != null && token.isEmpty),
      customHeaders: headers,
      clearCustomHeaders: clearCustomHeaders || headers.isEmpty,
    );
    await _commitCredentialAndMetadata(
      connectionId: connId,
      previousCredentials: previousCredentials,
      nextCredentials: _ConnectionCredentials.fromConnection(current[idx]),
      connections: current,
      previousConnections: previousConnections,
    );
  });

  /// Updates the dashboard port + basic-auth credentials on an existing
  /// connection. Empty strings clear the corresponding field.
  Future<void> updateDashboardAuth(
    String connId, {
    int? dashboardPort,
    required String username,
    required String password,
    String? gatewayPrefix,
    String? dashboardPrefix,
    bool? dashboardProxied,
  }) => _withSavedListTransaction([connId], () async {
    final current = await _loadConnectionsWithSecrets();
    final idx = current.indexWhere((c) => c.id == connId);
    if (idx < 0) return;
    final previousCredentials = _ConnectionCredentials.fromConnection(
      current[idx],
    );
    final previousConnections = List<SavedConnection>.of(current);
    final u = username.trim();
    final p = password.trim();
    final gateway = gatewayPrefix?.trim();
    final dashboard = dashboardPrefix?.trim();
    current[idx] = current[idx].copyWith(
      fleetReconnect: false,
      gatewayPrefix: gateway == null || gateway.isEmpty ? null : gateway,
      clearGatewayPrefix: gateway != null && gateway.isEmpty,
      dashboardPrefix: dashboard == null || dashboard.isEmpty
          ? null
          : dashboard,
      clearDashboardPrefix: dashboard != null && dashboard.isEmpty,
      dashboardProxied: dashboardProxied,
      dashboardPortOverride: dashboardPort,
      clearDashboardPort: dashboardPort == null,
      dashboardUsername: u.isEmpty ? null : u,
      clearDashboardUsername: u.isEmpty,
      dashboardPassword: p.isEmpty ? null : p,
      clearDashboardPassword: p.isEmpty,
    );
    await _commitCredentialAndMetadata(
      connectionId: connId,
      previousCredentials: previousCredentials,
      nextCredentials: _ConnectionCredentials.fromConnection(current[idx]),
      connections: current,
      previousConnections: previousConnections,
    );
  });

  Future<void> updateApiKey(String connId, String apiKey) =>
      _withSavedListTransaction([connId], () async {
        final current = await _loadConnectionsWithSecrets();
        final idx = current.indexWhere((c) => c.id == connId);
        if (idx < 0) return;
        final previousCredentials = _ConnectionCredentials.fromConnection(
          current[idx],
        );
        final previousConnections = List<SavedConnection>.of(current);
        current[idx] = current[idx].copyWith(
          apiKey: apiKey,
          fleetReconnect: false,
        );
        await _commitCredentialAndMetadata(
          connectionId: connId,
          previousCredentials: previousCredentials,
          nextCredentials: _ConnectionCredentials.fromConnection(current[idx]),
          connections: current,
          previousConnections: previousConnections,
        );
      });

  /// Persists the selected server profile on the existing saved connection
  /// [connId] without creating duplicates or altering credentials, origin,
  /// prefixes, mTLS identity, or custom headers.
  ///
  /// Does not fire [ConnectionMutationBarrier] because the server account and
  /// credentials have not changed: any running turn in the original profile
  /// scope keeps its recovery authority intact while browsing another profile.
  Future<SavedConnection?> setGatewayProfile(
    String connId,
    String? gatewayProfile, {
    SavedConnection? current,
  }) async {
    final normalized = normalizeServerProfile(gatewayProfile);
    if (normalized != null && !isValidServerProfileName(normalized)) {
      throw ArgumentError.value(
        gatewayProfile,
        'gatewayProfile',
        'Invalid server profile name',
      );
    }
    SavedConnection? updated;
    await _withSavedListTransaction([], () async {
      final list = _connectionsFromMaps(_readConnectionMaps());
      final idx = list.indexWhere((c) => c.id == connId);
      if (idx < 0) return;
      // Migrate pre-upgrade unscoped drafts/aliases/held prompts once to the
      // saved pre-switch profile before persisting the new profile selection.
      await ComposerDraftStore.migrateLegacyConnectionDrafts(
        connectionId: connId,
        ownerProfile: list[idx].gatewayProfile,
      );
      final nextMeta = list[idx].copyWith(
        gatewayProfile: normalized,
        clearGatewayProfile: normalized == null,
      );
      list[idx] = nextMeta;
      await _saveAll(list);
      if (current != null && current.id == connId) {
        updated = current.copyWith(
          gatewayProfile: normalized,
          clearGatewayProfile: normalized == null,
        );
      } else {
        final encoded = await _readEncodedCredentials(connId);
        updated = encoded == null
            ? nextMeta
            : _applyCredentials(
                nextMeta,
                _ConnectionCredentials.decode(encoded),
              );
      }
    });
    return updated;
  }

  /// Longest display name a saved connection may be given.
  static const maxLabelLength = 40;

  /// Renames saved connection [connId] (#547). Only the display label
  /// changes: id, origin, credentials, profile and list position are kept,
  /// and no mutation barrier fires because the account is unchanged.
  /// [label] is trimmed; empty or longer than [maxLabelLength] is rejected.
  /// Returns the renamed metadata snapshot, or null for an unknown id.
  Future<SavedConnection?> renameConnection(String connId, String label) async {
    final clean = label.trim();
    if (clean.isEmpty || clean.characters.length > maxLabelLength) {
      throw ArgumentError.value(label, 'label', 'Invalid connection label');
    }
    SavedConnection? renamed;
    await _withSavedListTransaction([], () async {
      final list = _connectionsFromMaps(_readConnectionMaps());
      final idx = list.indexWhere((c) => c.id == connId);
      if (idx < 0) return;
      list[idx] = list[idx].copyWith(label: clean);
      await _saveAll(list);
      renamed = list[idx];
    });
    return renamed;
  }

  Future<void> deleteConnection(String id) =>
      _withSavedListTransaction([id], () async {
        final current = await _loadConnectionsWithSecrets();
        final index = current.indexWhere((connection) => connection.id == id);
        if (index < 0) return;
        final previousCredentials = _ConnectionCredentials.fromConnection(
          current[index],
        );
        final previousConnections = List<SavedConnection>.of(current);
        final previousTailnet = await _snapshotTailnetForRestore(id);
        await TailnetRuntime.instance.closeForImport(<String>{id});
        current.removeWhere((c) => c.id == id);
        await _commitCredentialAndMetadata(
          connectionId: id,
          previousCredentials: previousCredentials,
          nextCredentials: const _ConnectionCredentials(
            apiKey: '',
            dashboardPassword: null,
          ),
          connections: current,
          previousConnections: previousConnections,
          clearExtra: () => _tailnetSettings.clear(id),
          restoreExtra: () =>
              _tailnetSettings.restoreSnapshot(id, previousTailnet),
        );
        // A forgotten single-login gateway also forgets its browser sign-in,
        // unless another saved connection still uses the same dashboard.
        final removed = previousConnections[index];
        final url = removed.singleLoginUrl;
        if (url != null && !current.any((c) => c.singleLoginUrl == url)) {
          try {
            await HermesSignInVault.instance.setSession(url, null);
          } catch (_) {
            // The connection is gone either way; stale tokens are harmless.
          }
        }
      });

  /// Resets metadata and every identifiable credential bundle, including corrupt
  /// bundles/legacy rows. Native consent is independent of damaged metadata.
  /// Keep the list owner and revocation lease through verified removal/rollback;
  /// never delete credentials or certificate files on an optimistic cache change.
  Future<void> resetConnections() => _withSavedListTransaction([], () async {
    final previous = prefs.get(_key);
    final ids = <String>{};
    var hadCertificate = false;
    // Decode IDs individually: one corrupt row (or unrelated field) must not
    // orphan the recoverable siblings. Unrecoverable IDs cannot be guessed.
    if (previous is List) {
      for (final raw in previous.whereType<String>()) {
        try {
          final row = jsonDecode(raw);
          if (row is Map && row['client_certificate'] is Map) {
            hadCertificate = true;
          }
          if (row is Map &&
              row['id'] is String &&
              (row['id'] as String).isNotEmpty) {
            ids.add(row['id'] as String);
          }
        } catch (_) {
          // The sealed native binding may still identify the affected account.
        }
      }
    }
    if (_nativePushSupported) {
      try {
        final state = await _pushChannel.invokeMapMethod<String, dynamic>(
          'snapshot',
        );
        final bound = state?['connection'];
        if (bound is String && bound.isNotEmpty) ids.add(bound);
      } catch (_) {
        throw const CredentialStorageException(
          'Native push consent could not be read safely. Retry the connection reset.',
        );
      }
    }
    await _withConnectionMutation(ids, () async {
      // Preserve raw bytes, not decoded secrets: reset must also recover from a
      // corrupt bundle, and a failed cleanup must be able to restore it exactly.
      final previousCredentials = <String, String?>{};
      for (final id in ids) {
        previousCredentials[id] = await _readEncodedCredentials(id);
      }
      final attemptedIds = <String>[];
      try {
        if (!await prefs.remove(_key)) {
          throw const CredentialStorageException(
            'Saved connections could not be reset safely.',
          );
        }
        await prefs.reload();
        if (prefs.containsKey(_key)) {
          throw const CredentialStorageException(
            'Saved connections could not be reset safely.',
          );
        }
        for (final id in ids) {
          // A failed acknowledgement may follow a physical delete.
          attemptedIds.add(id);
          await _writeAndVerifyEncodedCredentials(id, null);
        }
      } catch (_) {
        var restored = true;
        for (final id in attemptedIds.reversed) {
          try {
            await _writeAndVerifyEncodedCredentials(
              id,
              previousCredentials[id],
            );
          } catch (_) {
            restored = false;
          }
        }
        try {
          await _restoreMetadata(previous);
          if (jsonEncode(prefs.get(_key)) != jsonEncode(previous)) {
            restored = false;
          }
        } catch (_) {
          restored = false;
        }
        // Provider exceptions can contain credentials. Report only the verified
        // rollback disposition, never the original exception or raw bundle.
        throw CredentialStorageException(
          restored
              ? 'Saved connections could not be reset safely. Previous configuration was preserved.'
              : 'Connection reset failed and the previous configuration could not be fully restored. Retry after checking secure storage.',
        );
      }
    });
    // Metadata removal and native cleanup are confirmed while the shared list
    // owner is still held. File leases protect identities in live editors.
    if (hadCertificate) {
      try {
        await _certificateFiles.deleteUnreferenced(const <String>[]);
      } catch (_) {
        // Optional collection never turns a committed reset into a failed save.
      }
    }
  });

  static SavedConnection _rebindSavedSnapshot(SavedConnection c) =>
      SavedConnection(
        id: c.id,
        label: c.label,
        host: c.host,
        port: c.port,
        apiKey: c.apiKey,
        useHttps: c.useHttps,
        gatewayPrefix: c.gatewayPrefix,
        dashboardPrefix: c.dashboardPrefix,
        dashboardProxied: c.dashboardProxied,
        desktopGatewayUrl: c.desktopGatewayUrl,
        dashboardPortOverride: c.dashboardPortOverride,
        dashboardUsername: c.dashboardUsername,
        dashboardPassword: c.dashboardPassword,
        gatewayProfile: c.gatewayProfile,
        clientCertificate: c.clientCertificate,
        singleLogin: c.singleLogin,
        signInMethod: c.signInMethod,
        fleetKind: c.fleetKind,
        fleetReconnect: c.fleetReconnect,
        tailnetEnabled: c.tailnetEnabled,
        customHeaders: c.customHeaders,
        deploymentToken: c.deploymentToken,
      );

  Future<T> _withSavedListTransaction<T>(
    Iterable<String> pendingIds,
    Future<T> Function() action,
  ) {
    // Fence queued targeted edits synchronously, including initially-off starts.
    // Import removals are discovered only after owning the current list.
    final lease = ConnectionMutationBarrier.begin(pendingIds);
    final previous = _savedListTail;
    final completed = Completer<void>();
    final tail = completed.future;
    _savedListTail = tail;
    Future<T> perform() async {
      try {
        if (previous != null) await previous;
        try {
          await prefs.reload();
        } catch (_) {
          throw const CredentialStorageException(
            'Saved connection metadata could not be read safely.',
          );
        }
        return await action();
      } finally {
        lease.release();
        // A completed Future must not retain its disposed fake-async zone.
        if (identical(_savedListTail, tail)) _savedListTail = null;
        completed.complete();
      }
    }

    return perform();
  }

  List<Map<String, dynamic>> _readConnectionMaps() {
    try {
      final jsonList = prefs.getStringList(_key) ?? const <String>[];
      return jsonList
          .map((json) => jsonDecode(json) as Map<String, dynamic>)
          .toList();
    } catch (_) {
      throw const CredentialStorageException(
        'Saved connection metadata could not be read safely.',
      );
    }
  }

  List<SavedConnection> _connectionsFromMaps(List<Map<String, dynamic>> maps) {
    try {
      return maps.map(SavedConnection.fromMap).toList();
    } catch (_) {
      throw const CredentialStorageException(
        'Saved connection metadata could not be read safely.',
      );
    }
  }

  SavedConnection _hydrateFromCachedCredentials(SavedConnection connection) {
    final encoded = _credentialStore.readCached(_credentialKey(connection.id));
    if (encoded == null) return connection;
    return _applyCredentials(
      connection,
      _ConnectionCredentials.decode(encoded),
    );
  }

  /// Attaches secrets held in the secure store to [connection].
  ///
  /// The client-key password is runtime-only for [ClientCertificateConfig]'s
  /// serializer, so it must be re-attached on every read.
  SavedConnection _applyCredentials(
    SavedConnection connection,
    _ConnectionCredentials credentials,
  ) {
    final certificate = connection.clientCertificate;
    return connection.copyWith(
      apiKey: credentials.apiKey,
      dashboardPassword: credentials.dashboardPassword,
      clearDashboardPassword: credentials.dashboardPassword == null,
      clientCertificate: certificate?.copyWith(
        privateKeyPassword: credentials.clientKeyPassword,
        clearPrivateKeyPassword: credentials.clientKeyPassword == null,
      ),
      deploymentToken: credentials.deploymentToken,
      clearDeploymentToken: credentials.deploymentToken == null,
      customHeaders: credentials.customHeaders,
      clearCustomHeaders: credentials.customHeaders.isEmpty,
    );
  }

  /// Own the full mutation, not just a one-shot invalidation while consent may
  /// still be off. Begin synchronously before any await; release only after the
  /// transaction/rollback and the matching native lease have settled. The
  /// injected platform boundary lets host tests exercise the actual IPC.
  Future<void> _withConnectionMutation(
    Iterable<String> connections,
    Future<void> Function() action,
  ) async {
    final lease = ConnectionMutationBarrier.begin(connections);
    final args = {
      'connections': lease.connections.toList(),
      'mutation': _uuid.v4(),
    };
    final native = _nativePushSupported;
    try {
      if (isWindowsPlatform) {
        try {
          await WindowsToastLedger.revokeConnections(lease.connections);
        } catch (_) {
          throw const CredentialStorageException(
            'Windows notification tickets could not be invalidated. Connection unchanged.',
          );
        }
      }
      if (native) {
        try {
          await finishPendingMobilePushChanges();
          await _pushChannel.invokeMethod<void>('beginConnectionChange', args);
        } catch (_) {
          throw const CredentialStorageException(
            'Native push consent could not be invalidated safely. Retry the connection change.',
          );
        }
      }
      await action();
    } finally {
      try {
        // Idempotent even if begin's reply was lost after native revocation.
        if (native) {
          try {
            await _finishMobilePushChange(args);
          } catch (_) {
            throw const CredentialStorageException(
              'Native push account change could not be completed safely. Retry the connection change.',
            );
          }
        }
      } finally {
        lease.release();
      }
    }
  }

  /// Complete only terminal native leases whose acknowledgement was lost.
  /// Called before fresh consent as well as before another account transaction.
  Future<void> finishPendingMobilePushChanges() async {
    if (!_nativePushSupported) return;
    for (final args in _pendingPushMutationEnds.values.toList()) {
      await _finishMobilePushChange(args);
    }
  }

  static Future<void> _finishMobilePushChange(Map<String, dynamic> args) async {
    final mutation = args['mutation'] as String;
    _pendingPushMutationEnds[mutation] = args;
    await _pushChannel.invokeMethod<void>('endConnectionChange', args);
    _pendingPushMutationEnds.remove(mutation);
  }

  Future<void> _commitCredentialAndMetadata({
    required String connectionId,
    required _ConnectionCredentials previousCredentials,
    required _ConnectionCredentials nextCredentials,
    required List<SavedConnection> connections,
    required List<SavedConnection> previousConnections,
    bool Function()? isCurrent,
    Future<void> Function()? clearExtra,
    Future<void> Function()? restoreExtra,
    void Function()? onCommitted,
  }) async {
    await _withConnectionMutation([connectionId], () async {
      var metadataAttempted = false;
      var extraCleared = false;
      void requireCurrent() {
        if (isCurrent != null && !isCurrent()) {
          throw StateError('Local runtime binding superseded');
        }
      }

      try {
        requireCurrent();
        if (clearExtra != null) {
          // Inside the fence: native push authority is already revoked.
          extraCleared = true;
          await clearExtra();
        }
        await _writeAndVerifyCredentials(connectionId, nextCredentials);
        requireCurrent();
        metadataAttempted = true;
        await _saveAll(connections);
        requireCurrent();
        // Publish lease handoff at the verified commit point, not after the
        // best-effort certificate sweep (which may await unrelated file I/O).
        onCommitted?.call();
      } catch (_) {
        try {
          await _writeAndVerifyCredentials(connectionId, previousCredentials);
          // Only the opt-in guarded local binding can be cancelled. Roll back
          // its metadata too, under the saved-list lease, before another writer.
          if (isCurrent != null && metadataAttempted) {
            await _saveAll(previousConnections);
          }
        } catch (_) {
          // Never attach platform errors: they may include storage secrets.
        }
        if (extraCleared && restoreExtra != null) {
          try {
            await restoreExtra();
          } catch (_) {
            // Same rule: the original failure is reported, sanitised.
          }
        }
        throw const CredentialStorageException(
          'Connection credentials could not be saved safely.',
        );
      }
    });
    // Only now that the metadata is committed is an old identity provably
    // unreferenced. A failed save above leaves every existing key file in
    // place, preserving the still-referenced identity.
    await _deleteUnreferencedCertificates(previousConnections, connections);
  }

  /// Reconciles released editor/import files against physical saved metadata.
  ///
  /// Share the list owner with account writes, including the reference read and
  /// collection. A failed save may have committed; unknown reachability must
  /// retain files. This best-effort cleanup never replaces the mutation error.
  Future<void> cleanupUnreferencedCertificates() async {
    try {
      await _withSavedListTransaction([], () async {
        final connections = _connectionsFromMaps(_readConnectionMaps());
        await _certificateFiles.deleteUnreferenced(
          _certificateDirectories(connections),
        );
      });
    } catch (_) {
      // Retry collection after a later successful physical metadata read.
    }
  }

  /// Removes certificate/key files no longer referenced by any connection.
  ///
  /// Runs only after a successful commit and is best-effort: storage cleanup
  /// must never turn a saved connection into a reported failure.
  Future<void> _deleteUnreferencedCertificates(
    List<SavedConnection> before,
    List<SavedConnection> after,
  ) async {
    final beforeDirs = _certificateDirectories(before);
    final afterDirs = _certificateDirectories(after);
    if (beforeDirs.length == afterDirs.length &&
        beforeDirs.containsAll(afterDirs)) {
      return;
    }
    try {
      await _certificateFiles.deleteUnreferenced(afterDirs);
    } catch (_) {
      // Leftover files are harmless; the connection change already succeeded.
    }
  }

  static Set<String> _certificateDirectories(
    List<SavedConnection> connections,
  ) {
    return <String>{
      for (final connection in connections)
        if (connection.clientCertificate case final certificate?)
          certificate.directoryPath,
    };
  }

  static bool _hasLegacyCertificatePassword(Map<String, dynamic> map) {
    final certificate = map['client_certificate'];
    if (certificate is! Map) return false;
    return certificate.containsKey('private_key_password');
  }

  Future<void> _writeAndVerifyCredentials(
    String connectionId,
    _ConnectionCredentials credentials,
  ) => _writeAndVerifyEncodedCredentials(
    connectionId,
    credentials.isEmpty ? null : credentials.encode(),
  );

  Future<void> _writeAndVerifyEncodedCredentials(
    String connectionId,
    String? encoded,
  ) async {
    final key = _credentialKey(connectionId);
    if (encoded == null) {
      await _credentialStore.delete(key);
      final readBack = await _credentialStore.read(key);
      if (readBack != null) {
        throw const CredentialStorageException(
          'Connection credentials could not be cleared safely.',
        );
      }
      return;
    }

    await _credentialStore.write(key, encoded);
    final readBack = await _credentialStore.read(key);
    if (readBack != encoded) {
      throw const CredentialStorageException(
        'Connection credentials could not be verified safely.',
      );
    }
  }

  Future<void> _saveAll(List<SavedConnection> list) async {
    final previous = prefs.getStringList(_key);
    try {
      final saved = await prefs.setStringList(
        _key,
        list.map((connection) => jsonEncode(connection.toMap())).toList(),
      );
      if (!saved) {
        throw const CredentialStorageException(
          'Connection metadata could not be saved safely.',
        );
      }
    } catch (_) {
      await _restoreMetadata(previous);
      throw const CredentialStorageException(
        'Connection metadata could not be saved safely.',
      );
    }
  }

  Future<void> _restoreMetadata(Object? previous) async {
    try {
      switch (previous) {
        case null:
          await prefs.remove(_key);
        case List<String>():
          await prefs.setStringList(_key, previous);
        case String():
          await prefs.setString(_key, previous);
        case bool():
          await prefs.setBool(_key, previous);
        case int():
          await prefs.setInt(_key, previous);
        case double():
          await prefs.setDouble(_key, previous);
      }
    } catch (_) {
      // Reload after rollback/ACK loss: optimistic metadata is not authority.
    }
    await prefs.reload();
  }

  static String _credentialKey(String connectionId) {
    final encodedId = base64Url
        .encode(utf8.encode(connectionId))
        .replaceAll('=', '');
    return '$_credentialKeyPrefix$encodedId';
  }
}

class ApiHealthCheckResult {
  final bool isHealthy;
  final Uri endpoint;
  final int? statusCode;

  const ApiHealthCheckResult._({
    required this.isHealthy,
    required this.endpoint,
    this.statusCode,
  });

  const ApiHealthCheckResult.success(Uri endpoint)
    : this._(isHealthy: true, endpoint: endpoint);

  const ApiHealthCheckResult.httpFailure(Uri endpoint, int statusCode)
    : this._(isHealthy: false, endpoint: endpoint, statusCode: statusCode);

  const ApiHealthCheckResult.networkFailure(Uri endpoint)
    : this._(isHealthy: false, endpoint: endpoint);

  String userMessage({required bool apiKeyProvided}) {
    if (isHealthy) return '';
    if (statusCode == 401 || statusCode == 403) {
      return apiKeyProvided
          ? 'API key was rejected by $endpoint (HTTP $statusCode).'
          : 'Server requires an API key. Enter your API_SERVER_KEY.';
    }
    if (statusCode == 404) {
      return 'Gateway endpoint $endpoint returned HTTP 404. Check the Gateway '
          'path prefix and reverse-proxy routes.';
    }
    if (statusCode case final code?) {
      return 'Gateway endpoint $endpoint returned HTTP $code.';
    }
    return 'Cannot reach Gateway endpoint $endpoint.';
  }
}

/// One page of the gateway's session list with its paging signal.
class SessionListPage {
  final List<Session> sessions;
  final bool hasMore;

  final Map<String, String> searchExcerpts;

  const SessionListPage({
    required this.sessions,
    required this.hasMore,
    this.searchExcerpts = const {},
  });
}

/// HTTP client for the Hermes Gateway API Server (port 8642).
///
/// Uses Bearer token auth. Same pattern as hermes-desktop.
class ApiClient {
  final http.Client _http;
  final String baseUrl;
  final String _apiKey;
  final String? _gatewayProfile;
  final Map<String, String> _customHeaders;

  /// How long a single request may take before the UI may surface an error.
  ///
  /// A gateway on a dead keep-alive socket can otherwise hang forever while
  /// the server already answered or closed the connection; every read path
  /// uses this bound so the user always gets a loadable error state.
  static const Duration requestTimeout = Duration(seconds: 20);

  // Keep the public parameter name `apiKey` while storing it privately.
  ApiClient({
    required String baseUrl,
    required String apiKey,
    String pathPrefix = '',
    String? gatewayProfile,
    ClientCertificateConfig? clientCertificate,
    Map<String, String> customHeaders = const <String, String>{},
    http.Client? httpClient,
  }) : _apiKey = apiKey,
       _customHeaders = normalizeRemoteHeaders(customHeaders),
       _gatewayProfile = gatewayProfile?.trim().isEmpty == true
           ? null
           : gatewayProfile?.trim(),
       baseUrl = SavedConnection.joinBaseUrl(baseUrl, pathPrefix),
       _http = NoGatewayRedirects(
         httpClient ?? _freshClient(clientCertificate),
       );

  /// The session/history client for [connection]: the API server for a
  /// classic connection, or the dashboard itself for a single-login one (no
  /// API key needed).
  static ApiClient forConnection(
    SavedConnection connection, {
    http.Client? httpClient,
  }) {
    if (connection.singleLogin) {
      return DashboardApiClient.fromConnection(
        connection,
        httpClient: httpClient,
      );
    }
    return ApiClient(
      baseUrl: connection.baseUrl,
      apiKey: connection.apiKey,
      pathPrefix: connection.gatewayPrefix ?? '',
      gatewayProfile: connection.gatewayProfile,
      clientCertificate: connection.clientCertificate,
      customHeaders: connection.customHeaders,
      httpClient: httpClient ?? transportFor(connection),
    );
  }

  /// The HTTP transport [forConnection] uses for [connection]: the tailnet's
  /// REST client when the connection routes through its tailnet, otherwise
  /// null (the default non-pooling client). Editors that probe a changed
  /// key or prefix use it so the probe takes the same route as real calls.
  static http.Client? transportFor(SavedConnection connection) =>
      connection.tailnetEnabled
      ? TailnetRuntime.factoryForConnection(
          connection,
        ).createRestClient(connection.clientCertificate)
      : null;

  /// Builds a client that does not pool keep-alive sockets.
  ///
  /// dart:io's pooled connections go stale silently (the server closed an
  /// idle connection; the client only notices on the *next* request, which
  /// then hangs). Home/tablet/LAN gateways are cheap to reconnect to, so a
  /// fresh TCP connection per request is a fair price for never wedging the
  /// session list on a stale socket.
  static http.Client _freshClient(ClientCertificateConfig? clientCertificate) {
    return const TlsClientFactory().createRestClient(clientCertificate);
  }

  Map<String, String> get _headers => {
    ..._customHeaders,
    'Authorization': 'Bearer $_apiKey',
    'Content-Type': 'application/json',
  };

  // ── Session listing ──────────────────────────────────────────────────

  /// One page of the gateway session list plus the server's paging signal.
  ///
  /// The gateway api_server caps `limit` at 200 and reports `has_more` from
  /// its recency window, so a client that never pages only ever sees the
  /// most recent page — which silently truncated the Unassigned bucket
  /// (sessions outside the first page never reached the device).
  Future<SessionListPage> getSessionsPage({
    int limit = 50,
    int offset = 0,
    String? title,
    Duration timeout = requestTimeout,
  }) async {
    final uri = Uri.parse('$baseUrl/api/sessions').replace(
      queryParameters: {
        'limit': '$limit',
        'offset': '$offset',
        if (title != null && title.isNotEmpty) 'title': title,
      },
    );
    final res = await _http.get(uri, headers: _headers).timeout(timeout);
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = data['data'] as List? ?? [];
    return SessionListPage(
      sessions: list
          .whereType<Map<String, dynamic>>()
          .map((s) => Session.fromJson(s))
          .toList(),
      hasMore: data['has_more'] == true,
    );
  }

  Future<List<Session>> getSessions({Duration timeout = requestTimeout}) async {
    final page = await getSessionsPage(timeout: timeout);
    return page.sessions;
  }

  /// Resolves an id or compression root to the visible canonical session.
  /// A notification or persisted Activity row may predate the current tip.
  /// [canContinue] fences each page, not just the final result. Notification
  /// navigation uses it to revoke captured credentials/consent while a request
  /// is suspended; other callers retain the original paging behaviour.
  /// [isCurrent] rechecks synchronous lifetime/configuration authority after
  /// every await, including the asynchronous continuation fence itself.
  Future<Session?> getSessionById(
    String sessionId, {
    Future<bool> Function()? canContinue,
    bool Function()? isCurrent,
  }) async {
    const pageSize = 50;
    var offset = 0;
    var pinBound = 0;
    var zeroNewPages = 0;
    final seen = <String>{};
    Session? exact;
    while (true) {
      if (canContinue != null && !await canContinue()) return null;
      if (isCurrent != null && !isCurrent()) return null;
      final result = await getSessionsPage(limit: pageSize, offset: offset);
      if (isCurrent != null && !isCurrent()) return null;
      if (canContinue != null && !await canContinue()) return null;
      if (isCurrent != null && !isCurrent()) return null;
      final continuations =
          result.sessions
              .where(
                (session) =>
                    session.lineageRootId == sessionId &&
                    session.id != sessionId,
              )
              .toList()
            ..sort((a, b) => b.lastActive.compareTo(a.lastActive));
      if (continuations.isNotEmpty) return continuations.first;
      var newRows = 0;
      for (final session in result.sessions) {
        if (seen.add(session.id)) newRows++;
        if (session.id == sessionId) {
          exact = session;
          if (session.lineageRootId != null &&
              session.lineageRootId != sessionId) {
            return session;
          }
        }
      }
      // A pin can back-fill an obsolete root before its current tip's window.
      // Keep it as fallback, not proof that the continuation does not exist.
      // A short page/has_more=false is not proof either; use the pin bound.
      final pins = result.sessions.where((session) => session.pinned).length;
      if (pins > pinBound) pinBound = pins;
      zeroNewPages = newRows == 0 ? zeroNewPages + 1 : 0;
      if (zeroNewPages >= (pinBound == 0 ? 1 : pinBound ~/ pageSize + 1)) {
        return exact;
      }
      offset += pageSize;
    }
  }

  /// Fetches the server-authoritative metadata for one stored session.
  ///
  /// Throws [SessionNotFoundException] only when the API server itself
  /// reports `session_not_found`; a bare 404 (for example a wrong path
  /// prefix) stays a generic failure, never proof of deletion.
  Future<Map<String, dynamic>> getSession(String sessionId) async {
    final encodedId = Uri.encodeComponent(sessionId);
    final res = await _http
        .get(Uri.parse('$baseUrl/api/sessions/$encodedId'), headers: _headers)
        .timeout(requestTimeout);
    if (res.statusCode == 404 && _errorCode(res.body) == 'session_not_found') {
      throw SessionNotFoundException(sessionId);
    }
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final session = data['session'];
    if (session is! Map) {
      throw const FormatException('Gateway returned no session metadata');
    }
    return Map<String, dynamic>.from(session);
  }

  static String? _errorCode(String body) {
    try {
      final data = jsonDecode(body);
      final error = data is Map ? data['error'] : null;
      final code = error is Map ? error['code'] : null;
      return code is String ? code : null;
    } on FormatException {
      return null;
    }
  }

  /// Persists a title on the API server for either chat transport. Unlike a
  /// session-scoped RPC this does not resume or create a live agent session.
  /// Returns the server's saved (potentially normalised) title.
  Future<String> renameSession({
    required String sessionId,
    required String title,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'must not be blank');
    }
    final encodedId = Uri.encodeComponent(sessionId);
    final response = await _http
        .patch(
          Uri.parse('$baseUrl/api/sessions/$encodedId'),
          headers: _headers,
          body: jsonEncode({'title': trimmed}),
        )
        .timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    }
    final data = jsonDecode(response.body);
    final saved = data is Map ? data['session'] : null;
    if (saved is! Map ||
        saved['id'] != sessionId ||
        saved['title'] is! String ||
        (saved['title'] as String).trim().isEmpty) {
      throw const FormatException('Gateway returned no saved session title');
    }
    return saved['title'] as String;
  }

  /// Persists a server-owned archive flag and verifies the exact target.
  /// Neither a sparse/mismatched PATCH response nor a failed read-back is
  /// reported as success; callers keep their current rows and offer retry.
  ///
  /// [clearPin] archives and unpins in one request, as Hermes Desktop does,
  /// so an archived chat does not stay in other clients' Pinned sections.
  /// Callers pass it only for a row the server reported pinned: gateways
  /// predating synced pins reject the `pinned` field. When the caller's row
  /// was stale (pinned on Desktop since it was read, or a search hit), the
  /// archive response still reports the server's pin, and a pinned result
  /// is cleared with a follow-up verified unpin. A confirmed archive
  /// therefore always leaves the chat unpinned on the server.
  Future<bool> setSessionArchived({
    required String sessionId,
    required bool archived,
    bool clearPin = false,
  }) async {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be blank');
    }
    var unpin = archived && clearPin;
    final encodedId = Uri.encodeComponent(sessionId);
    final response = await _http
        .patch(
          Uri.parse('$baseUrl/api/sessions/$encodedId'),
          headers: _headers,
          body: jsonEncode({'archived': archived, if (unpin) 'pinned': false}),
        )
        .timeout(requestTimeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    }
    final data = jsonDecode(response.body);
    final saved = data is Map ? data['session'] : null;
    if (saved is! Map ||
        saved['id'] != sessionId ||
        saved['archived'] != archived ||
        (unpin && saved['pinned'] != false)) {
      throw const FormatException(
        'Gateway returned no confirmed archive state',
      );
    }
    if (archived && !unpin && saved['pinned'] == true) {
      // Only a gateway with synced pins reports `pinned`, so it accepts the
      // field. A failure here propagates: retrying the archive is idempotent
      // and reaches this unpin again.
      await setSessionPinned(sessionId: sessionId, pinned: false);
      unpin = true;
    }
    final confirmed = await getSession(sessionId);
    if (confirmed['id'] != sessionId ||
        confirmed['archived'] != archived ||
        (unpin && confirmed['pinned'] != false)) {
      throw const FormatException('Gateway archive read-back did not match');
    }
    return archived;
  }

  /// Persists the server-owned pin flag Hermes Desktop also reads and writes
  /// (`PATCH /api/sessions/{id}` with only `pinned`). The server applies it
  /// to the whole compression lineage. Success requires both the PATCH
  /// response and an exact-id read-back to carry the requested boolean.
  Future<bool> setSessionPinned({
    required String sessionId,
    required bool pinned,
  }) async {
    if (sessionId.trim().isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be blank');
    }
    final encodedId = Uri.encodeComponent(sessionId);
    final response = await _http
        .patch(
          Uri.parse('$baseUrl/api/sessions/$encodedId'),
          headers: _headers,
          body: jsonEncode({'pinned': pinned}),
        )
        .timeout(requestTimeout);
    if (response.statusCode == 404 &&
        _errorCode(response.body) == 'session_not_found') {
      throw SessionNotFoundException(sessionId);
    }
    if (response.statusCode == 400 &&
        _errorCode(response.body) == 'unsupported_session_field') {
      throw const SyncedPinsUnsupportedException();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    }
    final data = jsonDecode(response.body);
    final saved = data is Map ? data['session'] : null;
    if (saved is! Map ||
        saved['id'] != sessionId ||
        saved['pinned'] != pinned) {
      throw const FormatException('Gateway returned no confirmed pin state');
    }
    final confirmed = await getSession(sessionId);
    if (confirmed['id'] != sessionId || confirmed['pinned'] != pinned) {
      throw const FormatException('Gateway pin read-back did not match');
    }
    return pinned;
  }

  // ── Messages ─────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getMessages(
    String sessionId, {
    int? limit,
    int offset = 0,
    bool latest = false,
  }) async {
    if (limit != null && limit < 0) {
      throw ArgumentError.value(limit, 'limit', 'must not be negative');
    }
    if (offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'must not be negative');
    }
    final query = <String, String>{
      if (limit != null) 'limit': '$limit',
      if (offset != 0) 'offset': '$offset',
      if (latest) 'order': 'latest',
    };
    final encodedId = Uri.encodeComponent(sessionId);
    final uri = Uri.parse(
      '$baseUrl/api/sessions/$encodedId/messages',
    ).replace(queryParameters: query.isEmpty ? null : query);
    final res = await _http.get(uri, headers: _headers).timeout(requestTimeout);
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = data['data'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  Future<void> deleteSession(String sessionId) async {
    final encodedId = Uri.encodeComponent(sessionId);
    final res = await _http
        .delete(
          Uri.parse('$baseUrl/api/sessions/$encodedId'),
          headers: _headers,
        )
        .timeout(requestTimeout);
    // Treat a stale local row as already synced: the remote no longer has it,
    // so the UI can safely remove it from history.
    if (res.statusCode == 404) return;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}: ${res.body}');
    }
  }

  // ── Models ───────────────────────────────────────────────────────────

  Future<List<String>> getModels() async {
    final res = await _http
        .get(Uri.parse('$baseUrl/v1/models'), headers: _headers)
        .timeout(requestTimeout);
    if (res.statusCode != 200) {
      return ['hermes-agent'];
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = data['data'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map((m) => (m['id'] as String?) ?? 'hermes-agent')
        .toList();
  }

  // ── Health check ─────────────────────────────────────────────────────

  Future<ApiHealthCheckResult> checkHealth() async {
    final healthEndpoint = Uri.parse('$baseUrl/health');
    var activeEndpoint = healthEndpoint;
    try {
      final health = await _http
          .get(healthEndpoint, headers: _headers)
          .timeout(const Duration(seconds: 5));
      if (health.statusCode != 200) {
        return ApiHealthCheckResult.httpFailure(
          healthEndpoint,
          health.statusCode,
        );
      }

      // /health may be intentionally public on some deployments. Confirm that
      // the saved API key can also reach an authenticated endpoint before the
      // add/update connection dialogs accept it as valid.
      final sessionsEndpoint = Uri.parse('$baseUrl/api/sessions');
      activeEndpoint = sessionsEndpoint;
      final sessions = await _http
          .get(sessionsEndpoint, headers: _headers)
          .timeout(const Duration(seconds: 5));
      if (sessions.statusCode != 200) {
        return ApiHealthCheckResult.httpFailure(
          sessionsEndpoint,
          sessions.statusCode,
        );
      }
      return ApiHealthCheckResult.success(sessionsEndpoint);
    } catch (_) {
      return ApiHealthCheckResult.networkFailure(activeEndpoint);
    }
  }

  Future<bool> healthCheck() async => (await checkHealth()).isHealthy;

  // ── Generic HTTP helpers (for Dashboard API compatibility) ────────────

  Future<Map<String, dynamic>> apiGet(String endpoint) async {
    final res = await _http
        .get(Uri.parse('$baseUrl/$endpoint'), headers: _headers)
        .timeout(requestTimeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> apiGetList(String endpoint) async {
    final res = await _http
        .get(Uri.parse('$baseUrl/$endpoint'), headers: _headers)
        .timeout(requestTimeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return jsonDecode(res.body) as List<dynamic>;
  }

  Future<Map<String, dynamic>> apiPost(
    String endpoint, {
    Map<String, dynamic>? body,
  }) async {
    final res = await _http
        .post(
          Uri.parse('$baseUrl/$endpoint'),
          headers: _headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  /// Answer one REST approval. Never retry a write or upgrade a captured
  /// generation: a lost acknowledgement or stale prompt is not consent to
  /// answer a successor. The run projection distinguishes canonical controls
  /// from legacy gateways when the SSE event did not carry a generation.
  Future<void> respondToRunApproval({
    required String runId,
    required String choice,
    String? requestId,
    Object? executionGeneration,
    bool canonicalControl = false,
    bool Function()? isCurrent,
  }) async {
    void check() {
      if (isCurrent != null && !isCurrent()) {
        throw StateError('Approval authority was revoked.');
      }
    }

    check();
    final endpoint = 'v1/runs/${Uri.encodeComponent(runId)}';
    var generation = executionGeneration;
    var canonical = canonicalControl || generation != null;
    if (generation != null && generation is! int) {
      throw const FormatException('Invalid approval execution generation');
    }
    if (generation == null) {
      final run = await apiGet(endpoint);
      check();
      canonical =
          canonical ||
          run.containsKey('pending_controls') ||
          run.containsKey('execution_generation');
      if (canonical) {
        final controls = run['pending_controls'];
        final matches = controls is List
            ? controls
                  .whereType<Map>()
                  .where(
                    (prompt) =>
                        prompt['kind'] == 'approval' &&
                        requestId != null &&
                        prompt['prompt_id'] == requestId,
                  )
                  .toList()
            : <Map>[];
        if (matches.length != 1) {
          throw StateError('This approval is no longer pending.');
        }
        generation = matches.single['execution_generation'];
        if (generation is! int || generation != run['execution_generation']) {
          throw const FormatException('Invalid approval execution generation');
        }
      }
    }
    if (canonical && (requestId == null || requestId.isEmpty)) {
      throw StateError('This approval has no exact prompt identity.');
    }
    check();
    final response = await _http
        .post(
          Uri.parse('$baseUrl/$endpoint/approval'),
          headers: _headers,
          body: jsonEncode({
            'choice': choice,
            'request_id': ?requestId,
            if (canonical) 'execution_generation': generation,
          }),
        )
        .timeout(requestTimeout);
    if (response.statusCode == 409) {
      final error = jsonDecode(response.body);
      final code = error is Map && error['error'] is Map
          ? error['error']['code']
          : null;
      if (code == 'stale_generation' || code == 'approval_not_pending') {
        throw StateError('This approval is no longer pending.');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode}');
    }
    final result = jsonDecode(response.body);
    final confirmed =
        result is Map &&
        (canonical
            ? result['run_id'] == runId &&
                  result['prompt_id'] == requestId &&
                  (result['status'] == 'resolved' ||
                      result['status'] == 'already_resolved')
            : result['object'] == 'hermes.run.approval_response');
    if (!confirmed) {
      throw const FormatException('Unexpected approval response');
    }
  }

  Future<void> apiDelete(String endpoint) async {
    final res = await _http
        .delete(Uri.parse('$baseUrl/$endpoint'), headers: _headers)
        .timeout(requestTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
  }

  // ── Model selection ───────────────────────────────────────────────────

  // API Server inventory uses its existing profile path prefix; legacy
  // Dashboard-compatible model routes additionally accept query/body profile.
  String _modelEndpoint(String endpoint, {Map<String, String>? extraQuery}) {
    final query = <String, String>{
      if (_gatewayProfile != null) 'profile': _gatewayProfile,
      ...?extraQuery,
    };
    return Uri(
      path: 'api/model/$endpoint',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  /// Legacy Dashboard-only profile metadata endpoint.
  Future<Map<String, dynamic>> getModelInfo() => apiGet(_modelEndpoint('info'));

  /// Model inventory exposed by both the Dashboard and API Server.
  Future<Map<String, dynamic>> getModelOptions({bool explicitOnly = false}) =>
      apiGet(
        _modelEndpoint(
          'options',
          extraQuery: explicitOnly
              ? const {'explicit_only': '1', 'include_unconfigured': '0'}
              : null,
        ),
      );

  /// Whether [getModelOptions] with `explicitOnly` really filters. The Hermes
  /// API server ignores `explicit_only` (it reads only `refresh` and
  /// `include_unconfigured`) and has no schema saying otherwise, so its
  /// `authenticated` rows can include another tool's credentials.
  Future<bool> confirmsExplicitModelOptions() async => false;

  /// Persists a model lock for one API Server session.
  Future<Map<String, dynamic>> setSessionModel({
    required String sessionId,
    required String provider,
    required String model,
    bool createSessionIfMissing = false,
  }) async {
    final body = {
      'provider': provider,
      'model': model,
      'require_model_lock': true,
    };
    if (createSessionIfMissing) {
      final response = await _http
          .post(
            Uri.parse('$baseUrl/api/sessions'),
            headers: _headers,
            body: jsonEncode({
              'id': sessionId,
              'source': 'api_server',
              ...body,
            }),
          )
          .timeout(requestTimeout);
      if (response.statusCode != 409) {
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw Exception('HTTP ${response.statusCode}: ${response.body}');
        }
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      // A turn or another client may have materialised the local draft while
      // the picker was open. Apply the lock to that existing row instead.
    }
    final encodedId = Uri.encodeComponent(sessionId);
    return apiPost('api/sessions/$encodedId/model', body: body);
  }

  // ── Dashboard-compatible helpers (may not work on the API Server) ─────

  Future<List<Map<String, dynamic>>> getSkills() async {
    final data = await apiGetList('api/skills');
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> setModel(
    String scope,
    String provider,
    String model,
  ) => apiPost(
    'api/model/set',
    body: {
      'scope': scope,
      'provider': provider,
      'model': model,
      'profile': ?_gatewayProfile,
    },
  );

  void close() => _http.close();
}

typedef ToolProgressCallback = void Function(Map<String, dynamic> progress);

/// SSE streaming chat client for the Gateway API Server.
class GatewayChatClient {
  /// Silence bound, not a turn deadline. Raw bytes (including SSE keepalives,
  /// tool/status events and fragmented UTF-8) renew it. Stock emits keepalives
  /// every 10 seconds while working, so long tools/turns can run indefinitely.
  static const Duration streamInactivityTimeout = Duration(seconds: 60);

  final ApiClient _api;
  final String _baseUrl;

  /// Per-call stream state: each sendMessageStreaming call owns a
  /// _LiveStream, and the client keeps only the current one, which
  /// cancelActiveMessage targets. (Previously three shared fields let a
  /// second send overwrite the first's slot and let cancel-then-resend
  /// reset the cancelled flag before the cancelled stream's onDone
  /// check ran — so a cancelled turn reported success and the orphaned
  /// subscription kept pushing tokens into stale callbacks.)
  _LiveStream? _liveStream;

  GatewayChatClient(this._api) : _baseUrl = _api.baseUrl;

  /// Generate a client-side session ID: `mob-<timestamp>-<uuid>`.
  static String generateSessionId() {
    return 'mob-${DateTime.now().millisecondsSinceEpoch}-${const Uuid().v4()}';
  }

  /// Build OpenAI chat-completions messages, preserving prior history and
  /// ensuring the newly typed user message is present exactly once at the end.
  static List<Map<String, dynamic>> buildChatCompletionMessages({
    required String message,
    List<Map<String, dynamic>>? history,
    String? imageDataUrl,
  }) {
    final messages = <Map<String, dynamic>>[];
    if (history != null && history.isNotEmpty) {
      for (final msg in history) {
        final role = (msg['role'] == 'agent' || msg['role'] == 'assistant')
            ? 'assistant'
            : 'user';
        final content = msg['content'];
        if (content == null || (content is String && content.isEmpty)) {
          continue;
        }
        messages.add({'role': role, 'content': content});
      }
    }

    final latest = message.trim();
    final latestContent = buildUserContent(
      message: latest,
      imageDataUrl: imageDataUrl,
    );
    final alreadyLast =
        imageDataUrl == null &&
        messages.isNotEmpty &&
        messages.last['role'] == 'user' &&
        (messages.last['content'] == latest ||
            messages.last['content'] == latestContent);
    if (alreadyLast) {
      messages[messages.length - 1] = {
        'role': 'user',
        'content': latestContent,
      };
    } else if (latest.isNotEmpty || imageDataUrl != null) {
      messages.add({'role': 'user', 'content': latestContent});
    }
    return messages;
  }

  /// Exact current-turn model content, also retained by local SSE history.
  static dynamic buildUserContent({
    required String message,
    String? imageDataUrl,
  }) {
    final latest = message.trim();
    if (imageDataUrl == null) return AndroidPromptContext.forModel(latest);
    return <Map<String, dynamic>>[
      {'type': 'text', 'text': AndroidPromptContext.forAttachment(latest)},
      {
        'type': 'image_url',
        'image_url': {'url': imageDataUrl},
      },
    ];
  }

  /// Token-only compatibility parser. Non-token, malformed and error frames
  /// return null; callers must not infer success from that. The streaming send
  /// uses [_decodeSseFrame] to retain completion and failure authority.
  static String? parseSseFrame(
    String frame, {
    ToolProgressCallback? onToolProgress,
  }) {
    final parsed = _decodeSseFrame(frame);
    if (parsed.toolProgress case final progress?) {
      onToolProgress?.call(progress);
    }
    final token = parsed.token;
    return token != null && token.isNotEmpty ? token : null;
  }

  static _SseFrame _decodeSseFrame(String frame) {
    var eventType = '';
    final dataLines = <String>[];
    for (final rawLine in frame.split('\n')) {
      final line = rawLine.endsWith('\r')
          ? rawLine.substring(0, rawLine.length - 1)
          : rawLine;
      if (line.startsWith('event:')) {
        eventType = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
    final data = dataLines.join('\n').trim();
    // event:error is authoritative even without JSON/data (or with [DONE]).
    if (eventType == 'error') {
      Object? payload;
      try {
        payload = jsonDecode(data);
      } catch (_) {
        payload = data == '[DONE]' ? null : data;
      }
      return _SseFrame(error: _streamErrorMessage(payload));
    }
    if (data.isEmpty) return const _SseFrame();
    if (data == '[DONE]') return const _SseFrame(done: true);

    final Object? parsed;
    try {
      parsed = jsonDecode(data);
    } catch (_) {
      return const _SseFrame(error: 'Gateway sent a malformed SSE frame.');
    }
    if (parsed is! Map<String, dynamic>) {
      return const _SseFrame(error: 'Gateway sent a malformed SSE frame.');
    }
    if (parsed['error'] != null || parsed['type'] == 'error') {
      return _SseFrame(error: _streamErrorMessage(parsed));
    }
    // Current Hermes annotates failed/partial completions as well as emitting
    // non-stop finish reasons. Neither can be overridden by a later [DONE].
    final hermes = parsed['hermes'];
    if (hermes is Map &&
        (hermes['completed'] == false ||
            hermes['partial'] == true ||
            hermes['failed'] == true ||
            (hermes['error'] != null && hermes['error'] != ''))) {
      return _SseFrame(error: _streamErrorMessage(hermes));
    }
    if (eventType == 'hermes.tool.progress') {
      return _SseFrame(toolProgress: parsed);
    }
    if (eventType == 'hermes.status') {
      return _SseFrame(status: parsed);
    }
    if (eventType == 'approval.request') {
      return _SseFrame(approval: parsed);
    }
    final choices = parsed['choices'];
    // Usage-only chunks and extension events do not carry completion evidence.
    if (choices == null || (choices is List && choices.isEmpty)) {
      return const _SseFrame();
    }
    if (choices is! List || choices.first is! Map) {
      return const _SseFrame(error: 'Gateway sent malformed SSE choices.');
    }
    final first = choices.first as Map;
    final finishReason = first['finish_reason'];
    if (finishReason != null && finishReason != 'stop') {
      return _SseFrame(
        error:
            'Assistant response did not finish successfully '
            '(finish_reason: $finishReason).',
      );
    }
    final delta = first['delta'];
    if (delta != null && delta is! Map) {
      return const _SseFrame(error: 'Gateway sent a malformed SSE delta.');
    }
    final content = delta is Map ? delta['content'] : null;
    if (content != null && content is! String) {
      return const _SseFrame(error: 'Gateway sent malformed SSE content.');
    }
    final reasoning = delta is Map ? delta['reasoning_content'] : null;
    if (reasoning != null && reasoning is! String) {
      return const _SseFrame(error: 'Gateway sent malformed SSE reasoning.');
    }
    return _SseFrame(
      token: content as String?,
      reasoning: reasoning as String?,
      successfulFinish: finishReason == 'stop',
      hasToolCalls:
          delta is Map &&
          (delta['tool_calls'] != null || delta['function_call'] != null),
    );
  }

  static String _streamErrorMessage(
    Object? payload, {
    String fallback = 'Assistant response did not finish successfully.',
  }) {
    if (payload is String && payload.trim().isNotEmpty) return payload;
    if (payload is Map) {
      final error = payload['error'];
      if (error != null) {
        return _streamErrorMessage(error, fallback: fallback);
      }
      final message = payload['message'];
      if (message is String && message.trim().isNotEmpty) return message;
    }
    return fallback;
  }

  /// Send a message and stream the assistant response token-by-token.
  ///
  /// [onDone] means a successfully completed assistant reply, not socket EOF.
  /// Require non-whitespace assistant content plus a complete `stop` frame or
  /// `[DONE]`. The latter supports older OpenAI-compatible gateways omitting a
  /// finish_reason, but never completes tool-call-only, failed or partial output.
  /// A stop frame is provisional until [DONE]/clean EOF so a trailing error wins.
  /// Malformed frames, non-stop finishes and EOF without success call [onError]
  /// exactly once and mute subsequent frames. Cancellation/supersession is silent.
  Future<void> sendMessageStreaming({
    required String message,
    required String sessionId,
    String? model,
    String? provider,
    List<Map<String, dynamic>>? history,
    String? imageDataUrl,
    required void Function(String token) onToken,
    ToolProgressCallback? onToolProgress,
    void Function(String reasoning)? onReasoning,
    void Function(Map<String, dynamic> status)? onStatus,
    void Function(Map<String, dynamic> approval)? onApproval,
    required void Function() onDone,
    required void Function(String error) onError,
  }) async {
    final messages = buildChatCompletionMessages(
      message: message,
      history: history,
      imageDataUrl: imageDataUrl,
    );

    final body = {
      'model': model ?? 'hermes-agent',
      if (provider?.trim().isNotEmpty == true) 'provider': provider!.trim(),
      'messages': messages,
      'stream': true,
    };

    final headers = {..._api._headers, 'X-Hermes-Session-Id': sessionId};
    final stream = _LiveStream();
    final previous = _liveStream;
    // A second concurrent send supersedes the first: cancel the old one
    // with its OWN state so its callbacks are muted rather than silently
    // drained into the new call's flags.
    if (previous != null) {
      previous.cancel();
    }
    _liveStream = stream;
    final completion = stream.completion;
    bool ownsStream() => !stream.cancelled && identical(_liveStream, stream);
    var callbackDelivered = false;
    void reportError(String error) {
      if (!ownsStream() || callbackDelivered) return;
      callbackDelivered = true;
      onError(error);
    }

    try {
      final request = http.AbortableRequest(
        'POST',
        Uri.parse('$_baseUrl/v1/chat/completions'),
        abortTrigger: stream.cancellation.future,
      );
      request.headers.addAll(headers);
      request.body = jsonEncode(body);

      final responseFuture = _api._http.send(request);
      final response = await Future.any<http.StreamedResponse?>([
        responseFuture.then<http.StreamedResponse?>((value) => value),
        stream.cancellation.future.then<http.StreamedResponse?>((_) => null),
      ]);
      if (response == null) {
        // AbortableRequest is honoured by package:http's production clients.
        // The race above is also a safe fallback for an injected/custom client
        // that ignores it: settle this send now, then discard any late body
        // without invoking user callbacks or closing the shared ApiClient.
        unawaited(
          responseFuture.then<void>((lateResponse) {
            final subscription = lateResponse.stream.listen((_) {});
            unawaited(subscription.cancel());
          }, onError: (Object _, StackTrace _) {}),
        );
        return;
      }

      if (stream.cancelled || !identical(_liveStream, stream)) {
        final subscription = response.stream.listen((_) {});
        await subscription.cancel();
        return;
      }

      var buffer = '';
      final errorBody = StringBuffer();
      String? failure;
      var terminal = false;
      var assistantTextSeen = false;
      var successfulFinishSeen = false;
      var toolCallsSeen = false;
      void finishBody([String? error]) {
        if (terminal) return;
        terminal = true;
        failure = error;
        if (!completion.isCompleted) completion.complete();
      }

      void acceptFrame(String rawFrame) {
        final frame = _decodeSseFrame(rawFrame);
        if (frame.error case final error?) {
          finishBody(error);
          return;
        }
        if (frame.done) {
          finishBody(
            !assistantTextSeen || (toolCallsSeen && !successfulFinishSeen)
                ? 'Stream ended without a completed assistant reply.'
                : null,
          );
          return;
        }
        if (frame.toolProgress case final progress?) {
          onToolProgress?.call(progress);
        }
        // A callback can cancel, abort, or synchronously start a newer send.
        if (!ownsStream()) return;
        if (frame.status case final status?) {
          onStatus?.call(status);
        }
        if (!ownsStream()) return;
        if (frame.approval case final approval?) {
          onApproval?.call(approval);
        }
        if (!ownsStream()) return;
        if (frame.reasoning case final reasoning? when reasoning.isNotEmpty) {
          onReasoning?.call(reasoning);
        }
        if (!ownsStream()) return;
        toolCallsSeen |= frame.hasToolCalls;
        successfulFinishSeen |= frame.successfulFinish;
        if (frame.token case final token? when token.isNotEmpty) {
          assistantTextSeen |= token.trim().isNotEmpty;
          onToken(token);
        }
      }

      stream.subscription = response.stream
          .timeout(streamInactivityTimeout)
          .transform(utf8.decoder)
          .listen(
            (chunk) {
              if (!ownsStream() || terminal) return;
              if (response.statusCode != 200) {
                errorBody.write(chunk);
                return;
              }
              buffer += chunk;
              // Keep delimiters buffered across TCP/UTF-8 chunks, including a
              // split between CR and LF. Never dispatch an unfinished EOF frame.
              var boundary = RegExp(r'\r?\n\r?\n').firstMatch(buffer);
              while (boundary != null && ownsStream() && !terminal) {
                final frame = buffer.substring(0, boundary.start);
                buffer = buffer.substring(boundary.end);
                try {
                  acceptFrame(frame);
                } catch (error) {
                  finishBody(error.toString());
                }
                boundary = RegExp(r'\r?\n\r?\n').firstMatch(buffer);
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              finishBody(error.toString());
            },
            onDone: () {
              if (terminal) return;
              if (response.statusCode != 200) {
                Object? payload;
                try {
                  payload = jsonDecode(errorBody.toString());
                } catch (_) {
                  // A proxy may return HTML/plain text rather than JSON.
                }
                finishBody(
                  _streamErrorMessage(
                    payload,
                    fallback: 'HTTP ${response.statusCode}',
                  ),
                );
              } else {
                finishBody(
                  buffer.trim().isNotEmpty ||
                          !assistantTextSeen ||
                          !successfulFinishSeen
                      ? 'Stream ended before the assistant response completed.'
                      : null,
                );
              }
            },
            cancelOnError: true,
          );
      await completion.future;
      // A protocol terminal can arrive before transport EOF. Cancel/join the
      // body before publishing a result or letting a detached owner close it.
      await stream.cancelSubscription();
      if (!ownsStream()) return;
      if (failure != null) {
        reportError(failure!);
      } else {
        callbackDelivered = true;
        onDone();
      }
    } catch (error) {
      reportError(error.toString());
    } finally {
      await stream.cancelSubscription();
      if (!completion.isCompleted) completion.complete();
      if (identical(_liveStream, stream)) {
        _liveStream = null;
      }
      // Distinct from body/protocol termination: this also joins cancellation,
      // callback dispatch and early exits before response headers arrive.
      if (!stream.settled.isCompleted) stream.settled.complete();
    }
  }

  /// Whether a send currently owns the live SSE stream.
  bool get isStreaming => _liveStream != null;

  /// Completes once the live stream settles: done, error, cancellation, or any
  /// other exit from the send — including the failures that never open a body
  /// stream (a rejected `send()`, a non-200 reply).
  ///
  /// Lets a caller that is going away hand the connection to a detached owner.
  /// Closing the HTTP client while a turn streams aborts the request, and the
  /// API server treats that client disconnect as an agent interrupt — the turn
  /// and its tool work die server-side. A failed stream still counts as settled:
  /// the caller's only need is for the socket to be finished with.
  Future<void> whenStreamSettles() async {
    final stream = _liveStream;
    if (stream == null) return;
    await stream.settled.future;
  }

  /// Cancels the current SSE response. The Hermes API server treats the
  /// resulting client disconnect as an agent interrupt.
  Future<bool> cancelActiveMessage() async {
    final stream = _liveStream;
    if (stream == null) return false;

    stream.cancel();
    await stream.settled.future;
    return true;
  }

  void abort() {
    _liveStream?.cancel();
    // NOTE: deliberately does NOT close the shared ApiClient's HTTP
    // client — the same ApiClient instance feeds the session list and
    // health checks, and closing it killed every later HTTP call on it.
  }
}

/// Parsed frame authority, separate from the token-only public compatibility API.
class _SseFrame {
  final String? token;
  final String? reasoning;
  final Map<String, dynamic>? toolProgress;
  final Map<String, dynamic>? status;
  final Map<String, dynamic>? approval;
  final String? error;
  final bool successfulFinish;
  final bool hasToolCalls;
  final bool done;

  const _SseFrame({
    this.token,
    this.reasoning,
    this.toolProgress,
    this.status,
    this.approval,
    this.error,
    this.successfulFinish = false,
    this.hasToolCalls = false,
    this.done = false,
  });
}

/// Per-call SSE stream state owned by one sendMessageStreaming call.
class _LiveStream {
  /// Body/protocol termination wakes the send; [settled] also joins cleanup.
  final Completer<void> completion = Completer<void>();
  final Completer<void> settled = Completer<void>();
  final Completer<void> cancellation = Completer<void>();
  StreamSubscription<String>? subscription;
  Future<void>? _subscriptionCancellation;
  bool cancelled = false;

  void cancel() {
    cancelled = true;
    if (!cancellation.isCompleted) cancellation.complete();
    if (!completion.isCompleted) completion.complete();
    unawaited(cancelSubscription());
  }

  Future<void> cancelSubscription() {
    final sub = subscription;
    if (sub == null) return Future<void>.value();
    return _subscriptionCancellation ??= _joinCancellation(sub);
  }

  Future<void> _joinCancellation(StreamSubscription<String> sub) async {
    try {
      await sub.cancel();
    } catch (_) {
      // Cleanup failure must not strand detached waiters or create a second
      // terminal callback. The body outcome already owns response authority.
    }
  }
}

/// A non-200 answer from a dashboard API call, carrying the status code so
/// callers can distinguish authoritative outcomes (404 = the resource is
/// definitively absent) from unknowable ones (403/5xx/timeout = existence
/// cannot be determined). Callers that must never act on a guess — like
/// the project folder provisioner — branch on this instead of string-
/// matching a bare Exception.
class DashboardHostKeyChanged implements Exception {
  const DashboardHostKeyChanged();
}

class DashboardHttpException implements Exception {
  final int statusCode;
  const DashboardHttpException(this.statusCode);

  @override
  String toString() => 'HTTP $statusCode';
}

/// The dashboard origin could not supply credentials for an unauthenticated
/// connection: its homepage answered with a non-200 (so the origin is not a
/// Hermes dashboard, or is not reachable) or served no SPA session token (so
/// it is gated and needs configured dashboard credentials).
///
/// Typed so a caller can tell "there is no dashboard here" apart from "this
/// dashboard wants a login" without parsing a message. [toString] keeps the
/// original wording so existing diagnostics read the same.
class DashboardAuthUnavailableException implements Exception {
  final String reason;

  /// The homepage status when the origin answered, else null.
  final int? statusCode;

  const DashboardAuthUnavailableException(this.reason, {this.statusCode});

  @override
  String toString() => reason;
}

/// A bounded native preview/download exceeded its caller's memory budget.
class DownloadSizeLimitException implements Exception {
  const DownloadSizeLimitException();

  @override
  String toString() => 'DownloadSizeLimitException';
}

/// Client for the Hermes Dashboard REST API.
///
/// Three auth modes, picked by proxy configuration and supplied credentials:
///
///  * **Proxied dashboard** — when [proxied] is true, upstream infrastructure
///    injects auth and the app sends clean JSON requests with no dashboard
///    session token or cookie.
///  * **Password (gated) dashboard** — when [username] and [password] are set,
///    performs the `/auth/password-login` flow (provider `basic`) and
///    authenticates subsequent `/api/` calls with the returned
///    `hermes_session_at` session cookie. This is what hermes-desktop does and
///    is required when the dashboard runs with basic-auth.
///  * **Insecure (open) dashboard** — when no credentials are given, falls back
///    to scraping the ephemeral SPA session token from the homepage. Only works
///    on a dashboard started with `--insecure`.
///
/// Used for Dashboard-only features: cron, memory, skills, settings.
class DashboardClient {
  final HttpClient Function() _upgradeClient;
  final http.Client _http;
  final String _baseUrl;
  final bool _proxied;
  final String? _username;
  final String? _password;
  final String? _gatewayProfile;
  String? _token;
  String? _cookie;
  String? _staleBearer;
  DateTime _renewedAhead = DateTime.fromMillisecondsSinceEpoch(0);
  int _authGeneration = 0;
  // In-flight auth requests, shared so concurrent /api calls trigger a single
  // login / token fetch instead of a thundering herd (the dashboard
  // rate-limits password logins).
  Future<String>? _cookieInFlight;
  Future<String>? _tokenInFlight;

  /// Deployment session token (X-Hermes-Session-Token), when configured.
  /// A token-mode connection never falls back to cookie/SPA auth.
  final String? _deploymentToken;

  /// Operator-supplied per-gateway HTTP headers, applied to every request.
  final Map<String, String> _customHeaders;

  /// The connection signs in through the browser flow (bearer tokens). With
  /// no stored sign-in there is nothing else to try: it has to sign in again.
  final bool _browserSignIn;

  /// The deployment token in use, or null when not configured.
  String? get deploymentToken => _deploymentToken;

  /// Validated per-gateway HTTP headers configured on this client.
  Map<String, String> get customHeaders => _customHeaders;

  String get baseUrl => _baseUrl;

  /// A fresh client with no dashboard auth on this dashboard's transport
  /// (TLS identity, and the embedded Tailscale node when the connection
  /// opted in). The caller closes it.
  http.Client createTransportClient() => IOClient(_upgradeClient());

  /// Selected connection profile; generic API helpers deliberately do not add it.
  String? get gatewayProfile => _gatewayProfile;

  bool get _usesPasswordAuth =>
      (_username?.isNotEmpty ?? false) && (_password?.isNotEmpty ?? false);

  DashboardClient({
    required String host,
    int port = 9119,
    bool useHttps = false,
    String pathPrefix = '',
    bool proxied = false,
    String? username,
    String? password,
    String? gatewayProfile,
    ClientCertificateConfig? clientCertificate,
    String? deploymentToken,
    Map<String, String> customHeaders = const <String, String>{},
    bool browserSignIn = false,
    TlsClientFactory tlsClientFactory = const TlsClientFactory(),
    http.Client? httpClient,
  }) : _proxied = proxied,
       _browserSignIn = browserSignIn,
       _upgradeClient = (() =>
           tlsClientFactory.createHttpClient(clientCertificate)),
       _username = username,
       _password = password,
       _deploymentToken =
           deploymentToken == null || deploymentToken.trim().isEmpty
           ? null
           : deploymentToken.trim(),
       _customHeaders = normalizeRemoteHeaders(customHeaders),
       _gatewayProfile = gatewayProfile?.trim().isEmpty == true
           ? null
           : gatewayProfile?.trim(),
       _baseUrl = SavedConnection.joinBaseUrl(
         '${Uri(scheme: useHttps ? 'https' : 'http', host: host)}:$port',
         pathPrefix,
       ),
       _http = NoGatewayRedirects(
         httpClient ?? tlsClientFactory.createRestClient(clientCertificate),
       );

  /// Pure base URL calculation matching [DashboardClient.fromConnection]
  /// without allocating an [http.Client].
  static String baseUrlForConnection(SavedConnection connection) {
    final origin = Uri.parse(
      DesktopGatewayClient.normalizedGatewayBaseUrl(connection),
    );
    return SavedConnection.joinBaseUrl(
      '${Uri(scheme: origin.scheme, host: origin.host)}:${origin.port}',
      origin.path == '/' ? '' : origin.path,
    );
  }

  /// Builds every dashboard consumer from the same origin as the WebSocket.
  /// API-server Bearer credentials are deliberately not part of this client.
  factory DashboardClient.fromConnection(
    SavedConnection connection, {
    TlsClientFactory? tlsClientFactory,
    http.Client? httpClient,
  }) {
    final effectiveFactory =
        tlsClientFactory ?? TailnetRuntime.factoryForConnection(connection);
    final origin = Uri.parse(
      DesktopGatewayClient.normalizedGatewayBaseUrl(connection),
    );
    return DashboardClient(
      host: origin.host,
      port: origin.port,
      useHttps: origin.scheme == 'https',
      pathPrefix: origin.path == '/' ? '' : origin.path,
      proxied: connection.dashboardProxied,
      username: connection.dashboardUsername,
      password: connection.dashboardPassword,
      gatewayProfile: connection.gatewayProfile,
      clientCertificate: connection.clientCertificate,
      deploymentToken: connection.deploymentToken,
      customHeaders: connection.customHeaders,
      browserSignIn: connection.usesBrowserSignIn,
      tlsClientFactory: effectiveFactory,
      httpClient: httpClient,
    );
  }

  /// Clears cached auth only when the failed request used the current auth
  /// generation. Concurrent stale 401s therefore cannot invalidate a newer
  /// replacement login started by the first failure.
  void _resetAuth({int? ifGeneration}) {
    if (ifGeneration != null && ifGeneration != _authGeneration) return;
    _authGeneration++;
    // A 401 on a browser sign-in means the access token expired: the next
    // request refreshes it once (shared with every other client in the app).
    _staleBearer = HermesSignInVault.instance.sessionFor(_baseUrl)?.accessToken;
    _token = null;
    _cookie = null;
    _cookieInFlight = null;
    _tokenInFlight = null;
  }

  /// Returns the session cookie, reusing a cached value or an in-flight login.
  Future<String> _getCookie() {
    final cached = _cookie;
    if (cached != null) return Future.value(cached);
    final inFlight = _cookieInFlight;
    if (inFlight != null) return inFlight;
    final generation = _authGeneration;
    final future = _login();
    _cookieInFlight = future;
    // Cache only if this login still belongs to the active generation. A stale
    // login completing after a 401 reset must not overwrite its replacement.
    future
        .then((cookie) {
          if (_authGeneration == generation &&
              identical(_cookieInFlight, future)) {
            _cookie = cookie;
          }
        })
        .whenComplete(() {
          if (identical(_cookieInFlight, future)) _cookieInFlight = null;
        })
        .ignore();
    return future;
  }

  // Credential acquisition is single-origin. A proxy redirect cannot receive
  // Cloudflare headers or decide where a password, cookie or ticket goes.
  Future<http.Response> _authRequest(
    String method,
    Uri uri, {
    required Map<String, String> headers,
    String? body,
  }) async {
    final request = http.Request(method, uri)..followRedirects = false;
    request.headers.addAll(headers);
    if (body != null) request.body = body;
    return http.Response.fromStream(
      await _http.send(request).timeout(ApiClient.requestTimeout),
    ).timeout(ApiClient.requestTimeout);
  }

  /// Logs in against the `basic` password provider and caches the session
  /// cookie. Throws on failure (bad credentials → 401, etc.).
  Future<String> _login() async {
    final res = await _authRequest(
      'POST',
      Uri.parse('$_baseUrl/auth/password-login'),
      headers: {
        ..._customHeaders,
        'Content-Type': 'application/json',
        ..._customHeaders,
        ...HermesSignInVault.instance.accessHeadersFor(Uri.parse(_baseUrl)),
      },
      body: jsonEncode({
        'provider': 'basic',
        'username': _username,
        'password': _password,
      }),
    );
    if (res.statusCode == 401) {
      throw Exception('Dashboard login failed: invalid username or password');
    }
    if (res.statusCode != 200) {
      throw Exception('Dashboard login failed: HTTP ${res.statusCode}');
    }
    final setCookie = res.headers['set-cookie'] ?? '';
    // The `http` package folds multiple Set-Cookie headers into one
    // comma-joined string; cookie expiry dates also contain commas, so match
    // each cookie by name and take its value up to the first delimiter.
    // Every name may carry the __Host-/__Secure- prefixes Hermes uses on HTTPS
    // binds and the `_<gateway>` suffix its gateway Webapp appends to all
    // sign-in cookie names (the suffix is a 16-char hex digest of the
    // gateway's home). The matched names are sent back verbatim.
    String? matchCookie(String name) {
      final match = RegExp(
        '((?:__Host-|__Secure-)?$name(?:_[0-9a-f]+)?)=([^;,\\s]+)',
      ).firstMatch(setCookie);
      return match == null ? null : '${match.group(1)}=${match.group(2)}';
    }

    final access = matchCookie('hermes_session_at');
    if (access == null) {
      throw Exception('Dashboard login succeeded but no session cookie found');
    }
    // Behind the gateway Webapp's sign-in gate a cookie session additionally
    // needs the sign-in binding the login just set: without it the gate treats
    // the session as signed out (`hermes_cli/webapp_sign_in.py`).
    final signIn = matchCookie('hermes_webapp_signin');
    return signIn == null ? access : '$access; $signIn';
  }

  /// Returns the SPA session token, reusing a cached value or an in-flight fetch.
  Future<String> _getToken() {
    final cached = _token;
    if (cached != null) return Future.value(cached);
    final inFlight = _tokenInFlight;
    if (inFlight != null) return inFlight;
    final generation = _authGeneration;
    final future = _fetchToken();
    _tokenInFlight = future;
    future
        .then((token) {
          if (_authGeneration == generation &&
              identical(_tokenInFlight, future)) {
            _token = token;
          }
        })
        .whenComplete(() {
          if (identical(_tokenInFlight, future)) _tokenInFlight = null;
        })
        .ignore();
    return future;
  }

  Future<String> _fetchToken() async {
    final res = await _authRequest(
      'GET',
      Uri.parse('$_baseUrl/'),
      headers: {
        ..._customHeaders,
        ...HermesSignInVault.instance.accessHeadersFor(Uri.parse(_baseUrl)),
      },
    );
    if (res.statusCode != 200) {
      throw DashboardAuthUnavailableException(
        'Dashboard not reachable',
        statusCode: res.statusCode,
      );
    }
    final match = RegExp(
      r'window\.__HERMES_SESSION_TOKEN__="([^"]+)";',
    ).firstMatch(res.body);
    if (match == null) {
      throw const DashboardAuthUnavailableException('Session token not found');
    }
    return match.group(1)!;
  }

  /// Whether a browser sign-in (bearer tokens) authenticates this origin.
  bool get usesBrowserSignIn =>
      HermesSignInVault.instance.sessionFor(_baseUrl) != null;

  Future<String?> _bearerHeader() async {
    final vault = HermesSignInVault.instance;
    var session = vault.sessionFor(_baseUrl);
    if (session == null) return null;
    final stale = _staleBearer;
    if (stale != null && stale == session.accessToken) {
      _staleBearer = null;
      session = await vault.refresh(
        _baseUrl,
        client: _http,
        expiredAccessToken: stale,
        customHeaders: _customHeaders,
      );
      // The gateway turned the refresh down: the user must sign in again.
      if (session == null) throw const DashboardHttpException(401);
    } else if (session.isExpiring &&
        DateTime.now().difference(_renewedAhead) > NativeSession.renewAhead) {
      // At most once per window: a phone whose clock runs ahead sees every
      // fresh token as expiring and must not renew on each request.
      _renewedAhead = DateTime.now();
      // Renew ahead of the expiry, as Hermes Desktop does, so no request has
      // to be refused first: the workspace reads never replay after a 401.
      final current = session;
      try {
        session = await vault.refresh(
          _baseUrl,
          client: _http,
          expiredAccessToken: current.accessToken,
          customHeaders: _customHeaders,
        );
      } on SocketException {
        // Could not renew right now. The token may still be good for this
        // request, and a 401 leads back here if it is not.
        session = current;
      }
      if (session == null) throw const DashboardHttpException(401);
    }
    return 'Bearer ${session.accessToken}';
  }

  Future<Map<String, String>> _authHeaders() async {
    final access = HermesSignInVault.instance.accessHeadersFor(
      Uri.parse(_baseUrl),
    );
    // Deployment token mode: the token is the credential. It is sent as the
    // X-Hermes-Session-Token header (the Desktop REST contract) and nothing
    // else — no bearer/SPA/cookie fallback. Custom headers are merged below
    // in a non-overriding way (auth wins). Authorization and x-hermes-session-token
    // are forbidden from the custom set, so this cannot be spoofed.
    final token = _deploymentToken;
    if (token != null) {
      return {
        ..._customHeaders,
        ...access,
        'X-Hermes-Session-Token': token,
        'Content-Type': 'application/json',
      };
    }
    final bearer = await _bearerHeader();
    if (bearer != null) {
      return {
        ..._customHeaders,
        ...access,
        'Authorization': bearer,
        'Content-Type': 'application/json',
      };
    }
    if (_proxied) {
      return {..._customHeaders, ...access, 'Content-Type': 'application/json'};
    }
    // The browser sign-in is gone (expired, or its refresh was turned down).
    // The homepage token below only exists on an ungated loopback dashboard,
    // so trying it would report an unreachable dashboard instead of the truth.
    if (_browserSignIn) throw const DashboardHttpException(401);
    if (_usesPasswordAuth) {
      return {
        ..._customHeaders,
        ...access,
        'Cookie': await _getCookie(),
        'Content-Type': 'application/json',
      };
    }
    return {
      ..._customHeaders,
      ...access,
      'X-Hermes-Session-Token': await _getToken(),
      'Content-Type': 'application/json',
    };
  }

  /// Sends one dashboard request and returns the raw response, retrying once
  /// with fresh credentials after a 401. For workspace reads use [workspaceJson]
  /// instead: it fences physical dispatch, forbids redirects and never replays.
  Future<http.Response> apiRequest(
    String method,
    String endpoint, {
    Object? body,
    Map<String, String>? queryParameters,
    Duration timeout = ApiClient.requestTimeout,
    bool retried = false,
    bool Function()? maySend,
  }) async {
    if (maySend != null && !maySend()) throw StateError('Request superseded');
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    // Search consent or owner admission may have been revoked while signing in or after a 401.
    if (maySend != null && !maySend()) throw StateError('Request superseded');
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final request = http.Request(method, uri)..headers.addAll(headers);
    // History reads carry the same credentials as the ticket request.
    request.followRedirects = false;
    if (body != null) request.body = body is String ? body : jsonEncode(body);
    final res = await http.Response.fromStream(
      await _http.send(request).timeout(timeout),
    ).timeout(timeout);
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiRequest(
        method,
        endpoint,
        body: body,
        queryParameters: queryParameters,
        maySend: maySend,
        timeout: timeout,
        retried: true,
      );
    }
    return res;
  }

  /// Internal transport for the audited workspace endpoint catalogue. No URL,
  /// auth headers, redirect, automatic retry or raw error body crosses it.
  Future<Object?> workspaceJson(
    List<String> segments, {
    required Map<String, String> query,
    required void Function() check,
    bool mintHostTerminalTicket = false,
    // Only typed fleet writes; no generic method/body override.
    String? webappDirection,
    bool makeWebappPrimary = false,
    bool startFleetUpdate = false,
    // Last admission gate, run after every await and immediately before the
    // request leaves. It may throw; nothing is sent when it does.
    void Function()? beforeSend,
  }) async {
    final data = await _workspaceJson(
      segments,
      query: query,
      check: check,
      mintHostTerminalTicket: mintHostTerminalTicket,
      webappDirection: webappDirection,
      makeWebappPrimary: makeWebappPrimary,
      startFleetUpdate: startFleetUpdate,
      beforeSend: beforeSend == null ? null : () async => beforeSend(),
    );
    // Negotiation only: a terminal credential never reaches the UI. The
    // library-private upgrade reads the ticket from _workspaceJson.
    return mintHostTerminalTicket ? true : data;
  }

  /// Closed machine-scoped SSH contract. No body, credentials or arbitrary
  /// ports: the serving gateway owns its saved destination and known_hosts.
  Future<Object?> managedSshJson({
    String? connectionId,
    required String method,
    required void Function() check,
  }) {
    if (!const {'GET', 'POST', 'DELETE'}.contains(method) ||
        (connectionId == null && method != 'GET')) {
      throw const FormatException('Invalid managed SSH operation');
    }
    return _workspaceJson(
      [
        'gateway-connections',
        if (connectionId != null) ...[connectionId, 'ssh'],
      ],
      query: const {},
      check: check,
      profileMethod: method,
      managedSsh: true,
    );
  }

  /// Never forward this content to `/fs/write-text`: the old route ignores
  /// preconditions. A distinct URL makes old gateways fail closed.
  Future<Object?> workspaceReplaceText({
    required String profile,
    required String sessionId,
    required String cwd,
    required String path,
    required String expectedHash,
    required String content,
    required void Function() check,
  }) => _workspaceJson(
    ['fs', 'replace-text-v1'],
    query: {'profile': profile},
    check: check,
    fileReplacement: {
      'session_id': sessionId,
      'cwd': cwd,
      'path': path,
      'expected_sha256': expectedHash,
      'content': content,
    },
  );

  /// An empty body cannot be a save. 400/413/415 means the route exists and
  /// refused the probe; 404 means a stock gateway has no such route.
  Future<int> workspaceReplaceTextProbe({
    required String profile,
    required void Function() check,
  }) async {
    try {
      await _workspaceJson(
        ['fs', 'replace-text-v1'],
        query: {'profile': profile},
        check: check,
        fileReplacement: const <String, String>{},
      );
      return 200;
    } on DashboardHttpException catch (error) {
      return error.statusCode;
    }
  }

  Future<Object?> _workspaceExchange(
    List<String> segments, {
    required Map<String, String> query,
    required void Function() check,
    required String method,
    Map<String, Object?>? body,
    Future<void> Function()? beforeSend,
  }) => _workspaceJson(
    segments,
    query: query,
    check: check,
    profileMethod: method,
    profileBody: body,
    beforeSend: beforeSend,
  );

  /// Posts one named Git mutation. The operation selects the route; callers
  /// cannot supply a URL, a git executable or an argument vector.
  Future<Object?> workspaceGitPost({
    required String operation,
    required Map<String, Object?> body,
    required String? profile,
    required void Function() check,
  }) {
    const allowed = <String, Set<String>>{
      'review/stage': {'path', 'file'},
      'review/unstage': {'path', 'file'},
      'review/revert': {'path', 'file'},
      'review/commit': {'path', 'message', 'push'},
      'review/push': {'path'},
      'review/create-pr': {'path'},
      'worktree/add': {'path', 'name', 'branch', 'base', 'existingBranch'},
      'worktree/remove': {'path', 'worktreePath', 'force'},
      'branch/switch': {'path', 'branch'},
    };
    final fields = allowed[operation];
    final segments = operation.split('/');
    if (fields == null ||
        segments.length < 2 ||
        body['path'] is! String ||
        (body['path'] as String).isEmpty ||
        body.keys.any((key) => !fields.contains(key)) ||
        segments.any(
          (segment) =>
              segment.isEmpty ||
              segment == '.' ||
              segment == '..' ||
              RegExp(r'[/\\%?#\x00-\x1f]').hasMatch(segment),
        )) {
      throw const FormatException('Unsupported git operation');
    }
    return _workspaceJson(
      ['git', ...segments],
      query: {'profile': ?profile},
      check: check,
      gitPost: {for (final entry in body.entries) entry.key: ?entry.value},
    );
  }

  Future<Object?> _workspaceJson(
    List<String> segments, {
    required Map<String, String> query,
    required void Function() check,
    bool mintHostTerminalTicket = false,
    Map<String, String>? fileReplacement,
    String? webappDirection,
    bool makeWebappPrimary = false,
    bool startFleetUpdate = false,
    // Last admission gate, awaited after every other await and immediately
    // before the request leaves. It may throw; nothing is sent when it does.
    Future<void> Function()? beforeSend,
    // Profile administration only: a closed catalogue (ProfileDashboardOp)
    // chooses the method; nothing else may.
    String? profileMethod,
    Map<String, Object?>? profileBody,
    Map<String, Object>? gitPost,
    bool managedSsh = false,
  }) async {
    if (segments.isEmpty ||
        segments.any(
          (s) =>
              s.isEmpty ||
              s == '.' ||
              s == '..' ||
              RegExp(r'[/\\%?#\x00-\x1f]').hasMatch(s),
        )) {
      throw const FormatException('Invalid workspace route');
    }
    if (mintHostTerminalTicket &&
        (segments.join('/') != 'webapp/socket-ticket' ||
            query['socket'] != 'host-terminal')) {
      throw const FormatException('Invalid ticket route');
    }
    if ((mintHostTerminalTicket ? 1 : 0) +
            (fileReplacement != null ? 1 : 0) +
            (gitPost != null ? 1 : 0) >
        1) {
      throw const FormatException('Invalid workspace route');
    }
    check();
    final base = Uri.parse(_baseUrl);
    final uri = base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        ...segments,
      ],
      queryParameters: query.isEmpty ? null : query,
    );
    final patchDirection = webappDirection != null;
    if (startFleetUpdate &&
        (segments.join('/') != 'hermes/update' ||
            query.isNotEmpty ||
            patchDirection ||
            makeWebappPrimary ||
            mintHostTerminalTicket)) {
      throw const FormatException('Invalid remote update operation');
    }
    if ((patchDirection &&
            (segments.join('/') != 'ui-preferences' ||
                !const {'auto', 'ltr', 'rtl'}.contains(webappDirection))) ||
        (makeWebappPrimary &&
            (segments.length != 3 ||
                segments.first != 'gateway-connections' ||
                segments.last != 'primary')) ||
        ((patchDirection || makeWebappPrimary) &&
            (query.isNotEmpty || mintHostTerminalTicket))) {
      throw const FormatException('Invalid Webapp operation');
    }
    final fileWrite = fileReplacement != null;
    // A named Git mutation goes only to a git/ route and never rides along
    // with a Webapp, fleet or profile operation.
    if (gitPost != null &&
        (segments.first != 'git' ||
            patchDirection ||
            makeWebappPrimary ||
            startFleetUpdate ||
            profileMethod != null ||
            profileBody != null)) {
      throw const FormatException('Invalid git operation');
    }
    if (fileWrite &&
        (segments.join('/') != 'fs/replace-text-v1' ||
            patchDirection ||
            makeWebappPrimary ||
            startFleetUpdate ||
            mintHostTerminalTicket)) {
      throw const FormatException('Invalid file replacement operation');
    }
    if (profileMethod != null &&
        (!const {
              'GET',
              'POST',
              'PUT',
              'PATCH',
              'DELETE',
            }.contains(profileMethod) ||
            fileWrite ||
            patchDirection ||
            makeWebappPrimary ||
            startFleetUpdate ||
            mintHostTerminalTicket)) {
      throw const FormatException('Invalid profile operation');
    }
    final request = http.Request(
      profileMethod ??
          (patchDirection
              ? 'PATCH'
              : mintHostTerminalTicket ||
                    makeWebappPrimary ||
                    startFleetUpdate ||
                    fileWrite ||
                    gitPost != null
              ? 'POST'
              : 'GET'),
      uri,
    )..followRedirects = false;
    if (profileBody != null) {
      request.bodyBytes = utf8.encode(jsonEncode(profileBody));
    }
    request.headers.addAll(await _authHeaders());
    if (fileWrite || gitPost != null) {
      request.headers['Content-Type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(fileReplacement ?? gitPost));
    } else if (patchDirection || makeWebappPrimary || startFleetUpdate) {
      request.headers['Origin'] = base.origin;
      request.headers['Content-Type'] = 'application/json';
      request.body = patchDirection
          ? jsonEncode({
              'values': {
                'hermes.desktop.textDirection': webappDirection == 'auto'
                    ? null
                    : webappDirection,
              },
              'seed': false,
            })
          : '{}';
    }
    if (managedSsh && request.method != 'GET') {
      request.headers['Origin'] = base.origin;
    }
    check();
    // Last gate for a host update: nothing is sent when this throws.
    if (beforeSend != null) await beforeSend();
    check();
    final timeout = managedSsh
        ? const Duration(minutes: 5)
        : ApiClient.requestTimeout;
    final response = await _http.send(request).timeout(timeout);
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(timeout)) {
      check();
      if (response.statusCode != 200 && !managedSsh) {
        throw DashboardHttpException(response.statusCode);
      }
      if (bytes.length + chunk.length > 2 * 1024 * 1024) {
        throw const FormatException('Workspace response too large');
      }
      bytes.add(chunk);
    }
    check();
    final payload = bytes.takeBytes();
    if (response.statusCode != 200) {
      if (managedSsh && response.statusCode == 502) {
        // Read only the discriminator. Raw errors may contain secrets or paths.
        try {
          final error = jsonDecode(utf8.decode(payload));
          if (error is Map &&
              error['detail'] is Map &&
              error['detail']['kind'] == 'host-key-changed') {
            throw const DashboardHostKeyChanged();
          }
        } on FormatException {
          /* A malformed error remains a generic failure. */
        }
      }
      throw DashboardHttpException(response.statusCode);
    }
    final data = jsonDecode(utf8.decode(payload));
    if (!mintHostTerminalTicket) return data;
    if (data is! Map ||
        data['ticket'] is! String ||
        (data['ticket'] as String).isEmpty ||
        data['ttl_seconds'] is! int ||
        (data['ttl_seconds'] as int) <= 0) {
      throw const FormatException('Invalid terminal ticket');
    }
    return data['ticket']; // Library-private. Only the upgrade spends this.
  }

  /// Resolves the dashboard auth headers for a caller that issues its own
  /// requests against [baseUrl].
  ///
  /// Exposed so collaborators such as the session search client can reuse this
  /// client's cached cookie/token and its single-flight login, instead of
  /// re-implementing the auth ladder and triggering a second password login.
  Future<Map<String, String>> authHeaders() => _authHeaders();

  /// Mints the short-lived, single-use WebSocket ticket required by a secured
  /// Hermes Desktop gateway. The HTTP API cookie stays in this client; only the
  /// ticket is passed to the WebSocket URL.
  Future<String> mintWebSocketTicket({bool retried = false}) async {
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final res = await _authRequest(
      'POST',
      Uri.parse('$_baseUrl/api/auth/ws-ticket'),
      headers: headers,
    );
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return mintWebSocketTicket(retried: true);
    }
    if (res.statusCode != 200) {
      throw Exception(
        'Could not mint Desktop gateway WebSocket ticket: HTTP ${res.statusCode}',
      );
    }
    final data = _decodeMapResponse(res);
    final ticket = data['ticket'] as String?;
    if (ticket == null || ticket.isEmpty) {
      throw Exception('Desktop gateway returned no WebSocket ticket');
    }
    return ticket;
  }

  Map<String, dynamic> _decodeMapResponse(http.Response res) {
    final trimmed = res.body.trim();
    if (trimmed.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(trimmed);
    if (decoded is Map<String, dynamic>) return decoded;
    return {'data': decoded};
  }

  Future<Map<String, dynamic>> apiGet(
    String endpoint, {
    Map<String, String>? queryParameters,
    bool retried = false,
    Duration? timeout,
  }) async {
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final res = await _http
        .get(uri, headers: headers)
        .timeout(timeout ?? ApiClient.requestTimeout);
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiGet(
        endpoint,
        queryParameters: queryParameters,
        retried: true,
        timeout: timeout,
      );
    }
    if (res.statusCode != 200) throw DashboardHttpException(res.statusCode);
    return _decodeMapResponse(res);
  }

  Future<http.Response> apiGetBytes(
    String endpoint, {
    Map<String, String>? queryParameters,
    bool retried = false,
    int? maxBytes,
  }) async {
    if (maxBytes != null && maxBytes <= 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'must be positive');
    }
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final http.Response res;
    if (maxBytes == null) {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      final streamed = await _http
          .send(request)
          .timeout(ApiClient.requestTimeout);
      res = await http.Response.fromStream(
        streamed,
      ).timeout(ApiClient.requestTimeout);
    } else {
      final request = http.Request('GET', uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      final response = await _http
          .send(request)
          .timeout(ApiClient.requestTimeout);
      // Apply the budget to the stream, not after buffering the whole file.
      // Error bodies are unnecessary; discard them before re-authentication.
      if (response.statusCode != 200) {
        final subscription = response.stream.listen((_) {});
        await subscription.cancel();
        res = http.Response('', response.statusCode, headers: response.headers);
      } else {
        if ((response.contentLength ?? 0) > maxBytes) {
          final subscription = response.stream.listen((_) {});
          await subscription.cancel();
          throw const DownloadSizeLimitException();
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response.stream.timeout(
          ApiClient.requestTimeout,
        )) {
          if (bytes.length + chunk.length > maxBytes) {
            throw const DownloadSizeLimitException();
          }
          bytes.add(chunk);
        }
        res = http.Response.bytes(
          bytes.takeBytes(),
          response.statusCode,
          headers: response.headers,
        );
      }
    }
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiGetBytes(
        endpoint,
        queryParameters: queryParameters,
        retried: true,
        maxBytes: maxBytes,
      );
    }
    if (res.statusCode != 200) throw DashboardHttpException(res.statusCode);
    return res;
  }

  /// Streams [file] to `POST /api/files/upload-stream` as multipart form data
  /// (fields `path`, `overwrite`, `file`) without holding it in memory, the
  /// way Kyllene puts attachments too large for one WebSocket message on the
  /// gateway. Returns the raw response; [onProgress] hears bytes of the file
  /// sent so far. Retries once with fresh credentials after a 401.
  Future<http.Response> apiUploadStream(
    File file, {
    required String targetPath,
    required String filename,
    String mimeType = 'application/octet-stream',
    void Function(int sent, int total)? onProgress,
    bool retried = false,
  }) async {
    final authGeneration = _authGeneration;
    final headers = Map<String, String>.of(await _authHeaders())
      ..remove('Content-Type');
    final uri = Uri.parse('$_baseUrl/api/files/upload-stream');
    final random = Random.secure();
    final boundary =
        'ares-${List.generate(16, (_) => random.nextInt(16).toRadixString(16)).join()}';
    final headerName = filename.split('').where((c) {
      final unit = c.codeUnitAt(0);
      return unit >= 0x20 && unit <= 0x7e && c != '"' && c != r'\';
    }).join();
    String field(String name, String value) =>
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="$name"\r\n\r\n'
        '$value\r\n';
    final head = utf8.encode(
      '${field('path', targetPath)}${field('overwrite', 'false')}'
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="file"; '
      'filename="${headerName.isEmpty ? 'attachment' : headerName}"\r\n'
      'Content-Type: $mimeType\r\n\r\n',
    );
    final tail = utf8.encode('\r\n--$boundary--\r\n');
    final size = await file.length();
    final request = http.StreamedRequest('POST', uri)
      ..headers.addAll(headers)
      ..headers['Content-Type'] = 'multipart/form-data; boundary=$boundary'
      ..contentLength = head.length + size + tail.length;
    final responseFuture = _http.send(request);
    var sent = 0;
    try {
      request.sink.add(head);
      await for (final chunk in file.openRead()) {
        request.sink.add(chunk);
        sent += chunk.length;
        onProgress?.call(sent, size);
      }
      request.sink.add(tail);
    } finally {
      await request.sink.close();
    }
    // A large file over a slow link takes as long as it takes; only a stalled
    // reply gives up.
    final res = await http.Response.fromStream(
      await responseFuture.timeout(const Duration(minutes: 2)),
    ).timeout(const Duration(minutes: 2));
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiUploadStream(
        file,
        targetPath: targetPath,
        filename: filename,
        mimeType: mimeType,
        onProgress: onProgress,
        retried: true,
      );
    }
    return res;
  }

  /// Streams a large GET body straight into [target] instead of memory, so
  /// attachments up to [maxBytes] (1 GiB for chat deliveries) never sit in
  /// the Dart heap. Returns the response headers. [onProgress] reports bytes
  /// written and the advertised length when the server sends one.
  Future<Map<String, String>> apiDownloadToFile(
    String endpoint,
    File target, {
    Map<String, String>? queryParameters,
    required int maxBytes,
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
    bool retried = false,
  }) async {
    if (maxBytes <= 0) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'must be positive');
    }
    if (isCancelled?.call() == true) {
      throw StateError('Download cancelled');
    }
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    if (isCancelled?.call() == true) {
      throw StateError('Download cancelled');
    }
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    final response = await _http
        .send(request)
        .timeout(ApiClient.requestTimeout);
    if (isCancelled?.call() == true) {
      await response.stream.listen((_) {}).cancel();
      throw StateError('Download cancelled');
    }
    if (response.statusCode != 200) {
      await response.stream.listen((_) {}).cancel();
      if (response.statusCode == 401 && !retried && _deploymentToken == null) {
        _resetAuth(ifGeneration: authGeneration);
        return apiDownloadToFile(
          endpoint,
          target,
          queryParameters: queryParameters,
          maxBytes: maxBytes,
          onProgress: onProgress,
          isCancelled: isCancelled,
          retried: true,
        );
      }
      throw DashboardHttpException(response.statusCode);
    }
    final total = response.contentLength;
    if ((total ?? 0) > maxBytes) {
      await response.stream.listen((_) {}).cancel();
      throw const DownloadSizeLimitException();
    }
    final sink = target.openWrite();
    var received = 0;
    var complete = false;
    try {
      await for (final chunk in response.stream.timeout(
        ApiClient.requestTimeout,
      )) {
        if (isCancelled?.call() == true) {
          throw StateError('Download cancelled');
        }
        received += chunk.length;
        if (received > maxBytes) throw const DownloadSizeLimitException();
        sink.add(chunk);
        onProgress?.call(received, total);
      }
      await sink.flush();
      complete = true;
    } finally {
      await sink.close();
      if (!complete) {
        try {
          if (await target.exists()) await target.delete();
        } catch (_) {}
      }
    }
    return response.headers;
  }

  Future<List<dynamic>> apiGetList(
    String endpoint, {
    Map<String, String>? queryParameters,
    bool retried = false,
  }) async {
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final res = await _http
        .get(uri, headers: headers)
        .timeout(ApiClient.requestTimeout);
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiGetList(
        endpoint,
        queryParameters: queryParameters,
        retried: true,
      );
    }
    // Typed like [apiGet] so callers can branch on the status instead of
    // string-matching a bare Exception: a 404 from a list route is the
    // authoritative "this origin does not serve that resource", which is how
    // an API-server-only connection answers the dashboard's cron list.
    if (res.statusCode != 200) throw DashboardHttpException(res.statusCode);
    final decoded = jsonDecode(res.body);
    if (decoded is List<dynamic>) return decoded;
    if (decoded is Map<String, dynamic> && decoded['data'] is List<dynamic>) {
      return decoded['data'] as List<dynamic>;
    }
    throw Exception('Expected list response');
  }

  /// Lists server-archived sessions from the dashboard's session router.
  ///
  /// The gateway api_server that serves the chat transport ignores the
  /// `archived` query param entirely (live-verified: its list never
  /// contains archived rows), so the Chats browser's Archived chip reads
  /// them from the dashboard instead — the same `archived=only` router the
  /// dashboard's own Archived view uses, and the only stock Hermes surface
  /// that enumerates archived sessions. Requires dashboard credentials on
  /// the connection; callers degrade honestly when this throws.
  ///
  /// Pages to completion: the router caps each page at 100 rows. One request
  /// would silently truncate anyone with more than one page of archived chats.
  /// [gatewayProfile] scopes the read to the connection's Hermes profile
  /// (the router opens that profile's session DB); omitting it would list
  /// the dashboard process's own default profile instead — the wrong
  /// store on a multiplexed gateway.
  ///
  /// Termination is by offset/no-progress, never by comparing the
  /// accumulated row count against `total`: the same pinned back-fill
  /// semantics as the live list can repeat rows across pages, and an
  /// inflated `all.length >= total` would stop before every offset
  /// window has been read, truncating the archive. Rows are deduplicated
  /// by session id so repeats never surface twice. [maxPages] is an optional
  /// safety cap. A progressive browser can omit it, retain successful pages,
  /// and cancel when its owner is disposed without truncating old history.
  Future<List<Session>> getArchivedSessions({
    int pageSize = 100,
    int? maxPages = 200,
    int? firstPageSize,
    String? gatewayProfile,
    void Function(List<Session>)? onProgress,
    bool Function()? shouldContinue,
    bool Function()? isCancelled,
  }) async {
    if (pageSize < 1 ||
        pageSize > 100 ||
        (maxPages != null && maxPages < 1) ||
        (firstPageSize != null && (firstPageSize < 1 || firstPageSize > 100))) {
      throw ArgumentError('Invalid archived session paging limits');
    }
    final all = <Session>[];
    final seenIds = <String>{};
    var offset = 0;
    var exhausted = false;
    // Max pins on any page bounds the pin set, and
    // k consecutive zero-new windows consume k*pageSize disjoint pins.
    var pinBound = 0;
    var zeroNewWindowRows = 0;
    for (var page = 0; maxPages == null || page < maxPages; page++) {
      if (shouldContinue?.call() == false || (isCancelled?.call() ?? false)) {
        throw StateError('Archived session read cancelled');
      }
      final limit = page == 0 ? (firstPageSize ?? pageSize) : pageSize;
      final data = await apiGet(
        'sessions',
        queryParameters: {
          'archived': 'only',
          'order': 'recent',
          'limit': '$limit',
          'offset': '$offset',
          if (gatewayProfile != null && gatewayProfile.isNotEmpty)
            'profile': gatewayProfile,
        },
      );
      if (isCancelled?.call() ?? false) {
        throw StateError('Archived session scan cancelled');
      }
      final list = data['sessions'] as List? ?? [];
      final rows = list
          .whereType<Map<String, dynamic>>()
          .map((s) => Session.fromJson(s))
          .toList();
      var newRows = 0;
      for (final row in rows) {
        if (seenIds.add(row.id)) {
          all.add(row);
          newRows++;
        }
      }
      if (shouldContinue?.call() == false || (isCancelled?.call() ?? false)) {
        throw StateError('Archived session read cancelled');
      }
      if (newRows > 0) onProgress?.call(List.unmodifiable(all));
      offset += limit;
      // Totals/has_more can under-report or change between offset windows.
      // Require the client-side proof — one zero-new page is NOT exhaustion
      // when pins exist (an all-pin window repeats seen ids while unseen rows
      // remain); k consecutive zero-new windows past the pin bound are.
      final pinsOnPage = rows.where((row) => row.pinned).length;
      if (pinsOnPage > pinBound) pinBound = pinsOnPage;
      if (rows.isEmpty || newRows == 0) {
        zeroNewWindowRows += limit;
        if (zeroNewWindowRows > pinBound) {
          exhausted = true;
          break;
        }
      } else {
        zeroNewWindowRows = 0;
      }
    }
    if (!exhausted) {
      throw StateError(
        'Archived session list exceeded the $maxPages-page cap without '
        'reaching its end; refusing to present a possibly truncated '
        'archive as complete.',
      );
    }
    return all;
  }

  Map<String, String>? _cronQuery([Map<String, String>? parameters]) {
    final profile = _gatewayProfile;
    if (profile == null) return parameters;
    return {...?parameters, 'profile': profile};
  }

  Future<List<Map<String, dynamic>>> getCronJobs() async {
    final data = await apiGetList('cron/jobs', queryParameters: _cronQuery());
    return data.whereType<Map<String, dynamic>>().toList();
  }

  /// Exact-target readback after a cron edit, under the same profile authority.
  Future<Map<String, dynamic>> getCronJob(String jobId) => apiGet(
    'cron/jobs/${Uri.encodeComponent(jobId)}',
    queryParameters: _cronQuery(),
  );

  /// Run sessions produced by one cron job, newest first.
  ///
  /// Mirrors the desktop's `getCronJobRuns` (apps/desktop/src/api/cron.ts):
  /// runs are ordinary sessions with id `cron_{job_id}_{timestamp}` and
  /// `source='cron'`, enumerated by the dashboard's bounded id-range scan.
  /// This is the desktop-parity home for cron output: the chat list excludes
  /// machine-source rows, so per-job runs are browsed here instead.
  Future<List<Session>> getCronJobRuns(String jobId, {int limit = 20}) async {
    final data = await apiGet(
      'cron/jobs/${Uri.encodeComponent(jobId)}/runs',
      queryParameters: _cronQuery({'limit': '$limit'}),
    );
    final list = data['runs'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map((s) => Session.fromJson(s))
        .toList();
  }

  Future<Map<String, dynamic>> transcribeAudioRecording(String dataUrl) =>
      apiPost(
        'audio/transcribe',
        body: {'data_url': dataUrl, 'mime_type': 'audio/mp4'},
        queryParameters: _gatewayProfile == null
            ? null
            : {'profile': _gatewayProfile},
        timeout: const Duration(minutes: 3),
      );

  Future<Map<String, dynamic>> apiPost(
    String endpoint, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool retried = false,
    Duration timeout = ApiClient.requestTimeout,
  }) async {
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final res = await _http
        .post(
          uri,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(timeout);
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiPost(
        endpoint,
        body: body,
        queryParameters: queryParameters,
        retried: true,
        timeout: timeout,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return _decodeMapResponse(res);
  }

  Future<void> apiDelete(
    String endpoint, {
    Map<String, String>? queryParameters,
    bool retried = false,
  }) async {
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final res = await _http
        .delete(uri, headers: headers)
        .timeout(ApiClient.requestTimeout);
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiDelete(
        endpoint,
        queryParameters: queryParameters,
        retried: true,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
  }

  Future<Map<String, dynamic>> apiPut(
    String endpoint, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool retried = false,
    Duration timeout = ApiClient.requestTimeout,
  }) async {
    final authGeneration = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/$endpoint',
    ).replace(queryParameters: queryParameters);
    final res = await _http
        .put(
          uri,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(timeout);
    if (res.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: authGeneration);
      return apiPut(
        endpoint,
        body: body,
        queryParameters: queryParameters,
        retried: true,
        timeout: timeout,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return _decodeMapResponse(res);
  }

  /// OAuth is host-managed. Do not follow redirects with dashboard credentials.
  /// Remote authorization management requires TLS; loopback is for local hosts.
  OAuthTransportUnavailableReason? get providerOAuthUnavailableReason {
    final uri = Uri.parse(_baseUrl);
    if (uri.scheme != 'https' &&
        !{'localhost', '127.0.0.1', '::1'}.contains(uri.host)) {
      return OAuthTransportUnavailableReason.httpsRequired;
    }
    if (!_proxied &&
        !_usesPasswordAuth &&
        !usesBrowserSignIn &&
        _deploymentToken == null &&
        !{'localhost', '127.0.0.1', '::1'}.contains(uri.host)) {
      return OAuthTransportUnavailableReason.authenticationRequired;
    }
    return null;
  }

  Future<Map<String, dynamic>> _oauthRequest(
    String method,
    String path, {
    bool retried = false,
    Object? body,
    Map<String, String>? queryParameters,
  }) async {
    if (providerOAuthUnavailableReason != null) {
      throw StateError('OAuth transport unavailable');
    }
    final generation = _authGeneration;
    final headers = await _authHeaders();
    final uri = Uri.parse(
      '$_baseUrl/api/providers/oauth$path',
    ).replace(queryParameters: {...?_modelQuery(), ...?queryParameters});
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await (() async => http.Response.fromStream(
      await _http.send(request),
    ))().timeout(ApiClient.requestTimeout);
    if (response.statusCode == 401 && !retried && _deploymentToken == null) {
      _resetAuth(ifGeneration: generation);
      return _oauthRequest(
        method,
        path,
        retried: true,
        body: body,
        queryParameters: queryParameters,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Never expose provider response bodies, codes, tokens or auth errors.
      throw StateError('OAuth host request failed (${response.statusCode})');
    }
    return _decodeMapResponse(response);
  }

  Future<Map<String, dynamic>> getProviderOAuthCatalog() =>
      _oauthRequest('GET', '');

  Future<Map<String, dynamic>> startProviderOAuth(
    String providerId, {
    bool mobileBrowserReturn = false,
  }) {
    _validateOAuthId(providerId);
    return _oauthRequest(
      'POST',
      '/$providerId/start',
      queryParameters: mobileBrowserReturn
          ? const {'mobile_return': 'true'}
          : null,
    );
  }

  Future<Map<String, dynamic>> submitProviderOAuth(
    String providerId,
    String sessionId,
    String codeOrCallback,
  ) {
    _validateOAuthId(providerId);
    _validateOAuthId(sessionId);
    if (codeOrCallback.isEmpty || codeOrCallback.length > 16384) {
      throw ArgumentError('Invalid OAuth callback');
    }
    return _oauthRequest(
      'POST',
      '/$providerId/submit',
      body: {'session_id': sessionId, 'code': codeOrCallback},
    );
  }

  Future<Map<String, dynamic>> pollProviderOAuth(
    String providerId,
    String sessionId,
  ) {
    _validateOAuthId(providerId);
    _validateOAuthId(sessionId);
    return _oauthRequest('GET', '/$providerId/poll/$sessionId');
  }

  Future<void> cancelProviderOAuth(String sessionId) async {
    _validateOAuthId(sessionId);
    final result = await _oauthRequest('DELETE', '/sessions/$sessionId');
    if (result['ok'] != true) {
      throw StateError('OAuth cancellation not confirmed');
    }
  }

  /// Removes a provider account the gateway says can be disconnected.
  /// The request stays on the authenticated OAuth transport; no token is read.
  Future<void> disconnectProviderOAuth(String providerId) async {
    _validateOAuthId(providerId);
    final result = await _oauthRequest('DELETE', '/$providerId');
    if (result['ok'] == false) {
      throw StateError('OAuth disconnect not confirmed');
    }
  }

  static void _validateOAuthId(String value) {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,256}$').hasMatch(value)) {
      throw ArgumentError('Invalid OAuth identifier');
    }
  }

  /// Older FastAPI hosts silently ignore include_defaults=false and return
  /// expanded credentials with HTTP 200. Only the producer's declared GET
  /// contract proves support; neither successful config reads nor value masking
  /// can do so. Check before EVERY fallback read/write, so Retry can recover and
  /// a host downgrade cannot reuse previously established capability.
  Future<void> _requireRawFallbackConfig({
    bool retried = false,
    String? profile,
  }) async {
    try {
      final generation = _authGeneration;
      final headers = await _authHeaders();
      // OpenAPI lives at the Dashboard root, not under /api. Keep the normalised
      // proxy prefix and the same owned HTTP/mTLS client and auth ladder. This
      // schema is global: do not inject a profile or use /api/../ traversal.
      final request = http.Request('GET', Uri.parse('$_baseUrl/openapi.json'))
        ..followRedirects = false
        ..headers.addAll(headers);
      final response = await (() async => http.Response.fromStream(
        await _http.send(request),
      ))().timeout(ApiClient.requestTimeout);
      if (response.statusCode == 401 && !retried && _deploymentToken == null) {
        _resetAuth(ifGeneration: generation);
        return await _requireRawFallbackConfig(retried: true, profile: profile);
      }
      if (response.statusCode != 200) throw const FormatException();
      final schema = jsonDecode(response.body);
      if (schema is! Map || schema['paths'] is! Map) {
        throw const FormatException();
      }
      final path = (schema['paths'] as Map)['/api/config'];
      final operation = path is Map ? path['get'] : null;
      final parameters = operation is Map ? operation['parameters'] : null;
      if (parameters is! List || parameters.any((p) => p is! Map)) {
        throw const FormatException();
      }
      bool declaresQuery(String name, bool Function(Map) validSchema) {
        final matches = parameters.where((p) => p['name'] == name).toList();
        if (matches.length != 1) return false;
        final parameter = matches.single as Map;
        final type = parameter['schema'];
        return parameter['in'] == 'query' && type is Map && validSchema(type);
      }

      if (!declaresQuery('include_defaults', (s) => s['type'] == 'boolean')) {
        throw const FormatException();
      }
      if ((profile ?? _gatewayProfile) != null &&
          !declaresQuery('profile', (s) {
            if (s['type'] == 'string') return true;
            final alternatives = s['anyOf'];
            return alternatives is List &&
                alternatives.isNotEmpty &&
                alternatives.every(
                  (a) => a is Map && {'string', 'null'}.contains(a['type']),
                ) &&
                alternatives.any((a) => (a as Map)['type'] == 'string');
          })) {
        throw const FormatException();
      }
    } catch (_) {
      // Never expose schema/parser/network error bodies or credential-bearing
      // exception text, even to direct typed callers outside the widget.
      throw const FormatException('Raw fallback configuration unavailable');
    }
  }

  /// Raw saved values preserve ${ENV} references and opaque entry metadata.
  /// Deliberately project immediately; never store/log unrelated configuration.
  ///
  /// [profile] names another profile on this gateway (an agent's own list);
  /// null reads the connection's selected profile.
  Future<FallbackConfig> getFallbackConfig({
    String? profile,
    bool Function()? isCurrent,
  }) async {
    void checkCurrent() {
      if (isCurrent?.call() == false) {
        throw const FormatException('Stale fallback read');
      }
    }

    checkCurrent();
    await _requireRawFallbackConfig(profile: profile);
    checkCurrent();
    final config = await apiGet(
      'config',
      queryParameters: {
        ...?(profile == null ? _modelQuery() : {'profile': profile}),
        'include_defaults': 'false',
      },
    );
    checkCurrent();
    return FallbackConfig.fromConfig(config);
  }

  /// Only this chain is writable here. In particular, do not round-trip main,
  /// auxiliary, legacy fallback_model, credentials elsewhere, or server defaults.
  /// [profile] as in [getFallbackConfig].
  Future<bool> setFallbackProviders(
    List<FallbackEntry> entries, {
    String? profile,
  }) async {
    if (entries.any((entry) => !entry.complete)) {
      throw const FormatException('Incomplete fallback selection');
    }
    // Typed callers must be safe even without an earlier editor GET.
    await _requireRawFallbackConfig(profile: profile);
    final response = await apiPut(
      'config',
      body: {
        'config': {
          'fallback_providers': entries.map((e) => e.toJson()).toList(),
        },
        'profile': ?(profile ?? _gatewayProfile),
      },
    );
    return response['ok'] == true;
  }

  Future<Map<String, dynamic>> getAuxiliaryModels({
    String? profile,
    bool Function()? isCurrent,
  }) async {
    if (isCurrent?.call() == false) {
      throw const FormatException('Stale auxiliary read');
    }
    final result = await apiGet(
      'model/auxiliary',
      queryParameters: profile == null ? _modelQuery() : {'profile': profile},
    );
    if (isCurrent?.call() == false) {
      throw const FormatException('Stale auxiliary read');
    }
    return result;
  }

  // Model routes default to the dashboard launch profile when omitted.
  // Scope discovery and read-back too, without changing generic HTTP/auth.
  Map<String, String>? _modelQuery() =>
      _gatewayProfile == null ? null : {'profile': _gatewayProfile};

  Future<Map<String, dynamic>> setAuxiliaryModel({
    required String task,
    required String provider,
    required String model,
  }) => apiPost(
    'model/set',
    body: {
      'scope': 'auxiliary',
      'task': task,
      'provider': provider,
      'model': model,
      'confirm_expensive_model': false,
      'profile': ?_gatewayProfile,
    },
  );

  /// [setAuxiliaryModel] for the Models page. [confirmExpensive] is only for
  /// a choice the user has just agreed to against the gateway's own warning.
  /// The thinking level is left alone unless [setReasoningEffort] is true; a
  /// null level then clears it.
  Future<Map<String, dynamic>> assignAuxiliaryModel({
    required String task,
    required String provider,
    required String model,
    bool confirmExpensive = false,
    bool setReasoningEffort = false,
    String? reasoningEffort,
  }) => apiPost(
    'model/set',
    body: {
      'scope': 'auxiliary',
      'task': task,
      'provider': provider,
      'model': model,
      'confirm_expensive_model': confirmExpensive,
      if (setReasoningEffort) 'reasoning_effort': reasoningEffort,
      'profile': ?_gatewayProfile,
    },
  );

  /// [setModel] for the profile's default model, from the Models page.
  /// [confirmExpensive] is only for a choice the user has just agreed to
  /// against the gateway's own warning.
  Future<Map<String, dynamic>> assignMainModel(
    String provider,
    String model, {
    bool confirmExpensive = false,
  }) => apiPost(
    'model/set',
    body: {
      'scope': 'main',
      'provider': provider,
      'model': model,
      if (confirmExpensive) 'confirm_expensive_model': true,
      'profile': ?_gatewayProfile,
    },
  );

  /// Custom endpoint status for the main assignment, without retaining URLs or
  /// credential previews. Canonical standard URLs are not endpoint overrides.
  /// model/info omits base_url; config flattens model. The custom-endpoints route
  /// explicitly projects routing metadata; active named rows take precedence.
  Future<({String provider, String model, bool hasEndpoint})>
  getMainModelRoute() async {
    final data = await apiGet(
      'providers/custom-endpoints',
      queryParameters: _modelQuery(),
    );
    final current = data['current'];
    final endpoints = data['endpoints'];
    if (current is! Map ||
        current['provider'] is! String ||
        current['model'] is! String ||
        current['base_url'] is! String ||
        endpoints is! List ||
        endpoints.any((row) => row is! Map || row['is_current'] is! bool)) {
      throw const FormatException('Invalid main model routing metadata');
    }
    return (
      provider: current['provider'] as String,
      model: current['model'] as String,
      hasEndpoint:
          mainModelUsesCustomEndpoint(
            current['provider'] as String,
            current['base_url'] as String,
          ) ||
          endpoints.any((row) => row['is_current'] == true),
    );
  }

  /// For the NextGen Models page: the default model the gateway holds, and
  /// whether its endpoint address could be lost by assigning another model,
  /// because the app could not choose that address again. Fails closed: an
  /// address counts as the provider's own only when the gateway holds it
  /// under a name (and it matches), it is the provider's reviewed standard
  /// address, or it is the `process://` address a provider plugin registers
  /// for itself. Addresses are compared here and not kept.
  Future<({String provider, String model, bool endpointOnlyHere})>
  getMainModelEndpointOwnership() async {
    final data = await apiGet(
      'providers/custom-endpoints',
      queryParameters: _modelQuery(),
    );
    final current = data['current'];
    final endpoints = data['endpoints'];
    if (current is! Map ||
        current['provider'] is! String ||
        current['model'] is! String ||
        current['base_url'] is! String ||
        endpoints is! List ||
        endpoints.any((row) => row is! Map || row['is_current'] is! bool)) {
      throw const FormatException('Invalid main model routing metadata');
    }
    final provider = current['provider'] as String;
    final rawAddress = current['base_url'] as String;
    return (
      provider: provider,
      model: current['model'] as String,
      endpointOnlyHere: _endpointOnlyHere(
        provider,
        rawAddress,
        endpoints.cast<Map>(),
      ),
    );
  }

  static bool _endpointOnlyHere(
    String provider,
    String rawAddress,
    List<Map> endpoints,
  ) {
    final address = normaliseEndpointAddress(rawAddress);
    final key = provider.trim().toLowerCase();
    bool same(Map row) => normaliseEndpointAddress(row['base_url']) == address;
    // The row the gateway makes up for an endpoint that exists only in the
    // default-model setting.
    if (endpoints.any(
      (row) =>
          row['is_current'] == true &&
          (row['id'] == 'custom' || row['source'] == 'direct-config'),
    )) {
      return true;
    }
    final named = [
      for (final row in endpoints)
        if (row['is_current'] == true) row,
    ];
    // A named endpoint in use: safe only at its own address.
    if (named.isNotEmpty) return address.isNotEmpty && !named.every(same);
    if (address.isEmpty) return isUnnamedEndpointProvider(provider);
    if (isUnnamedEndpointProvider(provider)) return true;
    if (key.startsWith('custom:')) {
      // A legacy `custom_providers` entry the gateway does not mark as in
      // use by name: compare with the entry that name points to.
      final own = [
        for (final row in endpoints)
          if (row['source'] == 'custom_providers' &&
              'custom:${row['id']}'.toLowerCase() == key)
            row,
      ];
      return own.isEmpty || !own.every(same);
    }
    if (isProviderOwnProcessAddress(provider, rawAddress)) return false;
    final standard = isReviewedStandardEndpoint(provider, rawAddress);
    // No reviewed address for this provider: an address in this setting may
    // be one the user typed, and switching back would not restore it.
    return standard != true;
  }

  Future<Map<String, dynamic>> getModelInfo() =>
      apiGet('model/info', queryParameters: _modelQuery());
  Future<Map<String, dynamic>> getModelOptions({bool explicitOnly = false}) {
    final base = _modelQuery();
    final query = explicitOnly
        ? <String, String>{...?base, 'explicit_only': '1'}
        : base;
    return apiGet('model/options', queryParameters: query);
  }

  bool? _explicitModelOptions;
  DateTime? _explicitModelOptionsCheckedAt;
  Future<bool>? _explicitModelOptionsCheck;
  static const _explicitModelOptionsTtl = Duration(minutes: 10);

  /// Whether this dashboard honours `explicit_only` on `model/options`.
  ///
  /// Older dashboards ignore the query and still answer 200 with every
  /// provider they can find credentials for, all marked `authenticated`, and
  /// the answer has no field saying the filter ran. Only the producer's
  /// declared contract proves it: the `GET /api/model/options` operation in
  /// the root `/openapi.json` must declare a boolean `explicit_only` query.
  /// Any failure means "not confirmed", so a picker falls back to its safe
  /// default rather than trusting ambient credentials. A definite answer is
  /// kept for a few minutes per client so each picker open does not refetch
  /// the schema; failures are not kept.
  Future<bool> confirmsExplicitModelOptions() {
    final checkedAt = _explicitModelOptionsCheckedAt;
    final known = _explicitModelOptions;
    if (known != null &&
        checkedAt != null &&
        DateTime.now().difference(checkedAt) < _explicitModelOptionsTtl) {
      return Future.value(known);
    }
    return _explicitModelOptionsCheck ??= _readExplicitModelOptions()
        .whenComplete(() => _explicitModelOptionsCheck = null);
  }

  Future<bool> _readExplicitModelOptions({bool retried = false}) async {
    try {
      final generation = _authGeneration;
      final headers = await _authHeaders();
      // Same owned client, auth ladder and proxy prefix as the fallback
      // capability check; the schema is global, so no profile is added.
      final request = http.Request('GET', Uri.parse('$_baseUrl/openapi.json'))
        ..followRedirects = false
        ..headers.addAll(headers);
      final response = await (() async => http.Response.fromStream(
        await _http.send(request),
      ))().timeout(ApiClient.requestTimeout);
      if (response.statusCode == 401 && !retried && _deploymentToken == null) {
        _resetAuth(ifGeneration: generation);
        return await _readExplicitModelOptions(retried: true);
      }
      if (response.statusCode != 200) return false;
      final schema = jsonDecode(response.body);
      if (schema is! Map || schema['paths'] is! Map) return false;
      final path = (schema['paths'] as Map)['/api/model/options'];
      final operation = path is Map ? path['get'] : null;
      final parameters = operation is Map ? operation['parameters'] : null;
      final declared =
          parameters is List &&
          parameters.whereType<Map>().any((parameter) {
            final type = parameter['schema'];
            return parameter['name'] == 'explicit_only' &&
                parameter['in'] == 'query' &&
                type is Map &&
                type['type'] == 'boolean';
          });
      _explicitModelOptions = declared;
      _explicitModelOptionsCheckedAt = DateTime.now();
      return declared;
    } catch (_) {
      // Never surface schema, network or credential-bearing error text.
      return false;
    }
  }

  Map<String, String>? _portalQuery([int? days]) => {
    if (days != null) 'days': '$days',
    'profile': ?_gatewayProfile,
  };

  Future<Map<String, dynamic>> getPortal() =>
      apiGet('portal', queryParameters: _portalQuery());

  /// How long a usage report over [days] may take. The gateway answers only
  /// once the whole report is built, which on a long history takes a while
  /// (about a minute for a cold 90 days); the longest stays under a proxy's
  /// ~100 s limit (Kyllene's `reportWaitMillis`).
  static Duration analyticsWait(int days) => switch (days) {
    <= 7 => const Duration(seconds: 25),
    <= 30 => const Duration(seconds: 45),
    _ => const Duration(seconds: 100),
  };

  Future<Map<String, dynamic>> getAnalytics({int days = 30}) => apiGet(
    'analytics/usage',
    queryParameters: _portalQuery(days),
    timeout: analyticsWait(days),
  );
  Future<Map<String, dynamic>> getModelsAnalytics({int days = 30}) => apiGet(
    'analytics/models',
    queryParameters: _portalQuery(days),
    timeout: analyticsWait(days),
  );
  Future<List<Map<String, dynamic>>> getSkills() async {
    final data = await apiGetList('skills');
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> setModel(
    String scope,
    String provider,
    String model,
  ) => apiPost(
    'model/set',
    body: {
      'scope': scope,
      'provider': provider,
      'model': model,
      'profile': ?_gatewayProfile,
    },
  );

  // ── Cron job management ──────────────────────────────────────────────

  Future<Map<String, dynamic>> createJob({
    required String prompt,
    required String schedule,
    String name = '',
    String deliver = 'local',
  }) => apiPost(
    'cron/jobs',
    queryParameters: _cronQuery(),
    body: {
      'prompt': prompt,
      'schedule': schedule,
      'name': name,
      'deliver': deliver,
    },
  );

  static Map<String, dynamic> buildCronUpdateBody(
    Map<String, dynamic> updates,
  ) => {'updates': updates};

  Future<Map<String, dynamic>> updateJob(
    String jobId,
    Map<String, dynamic> updates, {
    Duration timeout = ApiClient.requestTimeout,
  }) => apiPut(
    'cron/jobs/${Uri.encodeComponent(jobId)}',
    queryParameters: _cronQuery(),
    body: buildCronUpdateBody(updates),
    timeout: timeout,
  );

  Future<Map<String, dynamic>> setJobPaused(
    String jobId, {
    required bool paused,
  }) => apiPost(
    'cron/jobs/${Uri.encodeComponent(jobId)}/${paused ? 'pause' : 'resume'}',
    queryParameters: _cronQuery(),
  );

  Future<Map<String, dynamic>> triggerJob(String jobId) => apiPost(
    'cron/jobs/${Uri.encodeComponent(jobId)}/trigger',
    queryParameters: _cronQuery(),
  );

  Future<void> deleteJob(String jobId) => apiDelete(
    'cron/jobs/${Uri.encodeComponent(jobId)}',
    queryParameters: _cronQuery(),
  );

  void close() => _http.close();
}
