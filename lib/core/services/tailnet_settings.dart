import 'dart:convert';

import 'credential_store.dart';

/// Non-secret embedded-node options. This object never contains an auth key.
final class TailnetConnectionSettings {
  const TailnetConnectionSettings({
    this.enabled = false,
    this.controlUrl = '',
    this.hostname = 'ares-android',
    // A saved node must survive the app being closed; an ephemeral node is
    // removed by Tailscale once offline and then needs a fresh auth key.
    this.ephemeral = false,
  });

  final bool enabled;
  final String controlUrl;
  final String hostname;
  final bool ephemeral;

  Map<String, Object> toJson() => <String, Object>{
    'enabled': enabled,
    'control_url': controlUrl,
    'hostname': hostname,
    'ephemeral': ephemeral,
  };

  factory TailnetConnectionSettings.fromJson(Map<String, dynamic> json) {
    final settings = TailnetConnectionSettings(
      enabled: json['enabled'] == true,
      controlUrl: (json['control_url'] as String?)?.trim() ?? '',
      hostname: (json['hostname'] as String?)?.trim() ?? 'ares-android',
      ephemeral: json['ephemeral'] != false,
    );
    settings.validate();
    return settings;
  }

  void validate() {
    final label = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');
    if (!label.hasMatch(hostname)) {
      throw const FormatException('Invalid embedded Tailscale hostname');
    }
    if (controlUrl.isEmpty) return;
    final uri = Uri.tryParse(controlUrl);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException('Invalid Tailscale control URL');
    }
  }
}

final class TailnetStoredSettings {
  const TailnetStoredSettings({required this.settings, this.hasAuthKey = false});

  final TailnetConnectionSettings settings;
  final bool hasAuthKey;

  /// Safe for display; never includes a prefix or suffix of the actual key.
  String get maskedAuthKey => hasAuthKey ? '••••••••••••' : '';
}

/// Per-connection opt-in and auth-key persistence in the same Keystore-backed
/// namespace as the other connection credentials. Nothing in this store is
/// added to SavedConnection.toMap or configuration exports.
final class TailnetSettingsStore {
  TailnetSettingsStore(this._credentials);

  static const String _prefix = 'connection_tailnet_v1.';
  final CredentialStore _credentials;

  String _key(String connectionId) {
    final id = base64Url
        .encode(utf8.encode(connectionId))
        .replaceAll('=', '');
    return '$_prefix$id';
  }

  Future<TailnetStoredSettings> read(String connectionId) async {
    final raw = await _credentials.read(_key(connectionId));
    if (raw == null) {
      return const TailnetStoredSettings(
        settings: TailnetConnectionSettings(),
      );
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final settings = TailnetConnectionSettings.fromJson(
        Map<String, dynamic>.from(json['settings'] as Map),
      );
      final authKey = json['auth_key'];
      if (authKey != null && authKey is! String) {
        throw const FormatException();
      }
      return TailnetStoredSettings(
        settings: settings,
        hasAuthKey: (authKey as String?)?.isNotEmpty == true,
      );
    } catch (_) {
      throw const CredentialStorageException(
        'Embedded Tailscale settings could not be read safely.',
      );
    }
  }

  Future<String?> _readAuthKey(String connectionId) async {
    final raw = await _credentials.read(_key(connectionId));
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as Map<String, dynamic>)['auth_key'] as String?;
    } catch (_) {
      throw const CredentialStorageException(
        'Embedded Tailscale settings could not be read safely.',
      );
    }
  }

  Future<void> write(
    String connectionId,
    TailnetConnectionSettings settings, {
    String? authKey,
    bool clearAuthKey = false,
  }) async {
    settings.validate();
    final normalizedKey = authKey?.trim();
    if (normalizedKey != null &&
        normalizedKey.isNotEmpty &&
        (!normalizedKey.startsWith('tskey-') ||
            normalizedKey.length > 4096 ||
            normalizedKey.contains(RegExp(r'\s')))) {
      throw const FormatException('Invalid Tailscale auth key');
    }
    final existing = clearAuthKey
        ? null
        : normalizedKey?.isNotEmpty == true
        ? normalizedKey
        : await _readAuthKey(connectionId);
    final encoded = jsonEncode(<String, Object?>{
      'settings': settings.toJson(),
      if (existing != null && existing.isNotEmpty) 'auth_key': existing,
    });
    final key = _key(connectionId);
    await _credentials.write(key, encoded);
    if (await _credentials.read(key) != encoded) {
      throw const CredentialStorageException(
        'Embedded Tailscale settings could not be verified safely.',
      );
    }
  }

  Future<void> clear(String connectionId) async {
    final key = _key(connectionId);
    await _credentials.delete(key);
    if (await _credentials.read(key) != null) {
      throw const CredentialStorageException(
        'Embedded Tailscale settings could not be cleared safely.',
      );
    }
  }

  /// Transaction-only snapshot for ConnectionManager rollback. Callers must not
  /// log, export, display, or retain this encoded value beyond the transaction.
  Future<String?> snapshotForRestore(String connectionId) => _credentials.read(
    _key(connectionId),
  );

  Future<void> restoreSnapshot(String connectionId, String? encoded) async {
    final key = _key(connectionId);
    if (encoded == null) {
      await _credentials.delete(key);
    } else {
      await _credentials.write(key, encoded);
    }
    if (await _credentials.read(key) != encoded) {
      throw const CredentialStorageException(
        'Embedded Tailscale settings could not be restored safely.',
      );
    }
  }

  /// Internal node-start boundary. The value is returned only to the native
  /// start call and is never included in status, metadata, logs, or exports.
  Future<String?> authKeyForStart(String connectionId) => _readAuthKey(
    connectionId,
  );
}
