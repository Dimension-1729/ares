import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../l10n/service_strings.dart';
import '../parked_automotive.dart';
import 'connection_manager.dart';
import 'connection_mutation_barrier.dart';
import 'mobile_push_api.dart';
import 'notification_prefs.dart';
import 'push_binding_key.dart';

/// A verified event route, not a URL or approval. Recheck [isRouteCurrent] after
/// any asynchronous session lookup, immediately before navigating.
class MobilePushRoute {
  const MobilePushRoute(
    this.connection,
    this.sessionId,
    this.eventId,
    this.authority,
  );
  final SavedConnection connection;
  final String sessionId;
  String? get roomId => authority['room_id'] as String?;
  final String eventId;
  final Map<String, dynamic> authority;
}

/// A read-only diagnosis, owned by its caller rather than shared consent state.
class MobilePushAvailability {
  const MobilePushAvailability._(this.status, this.error);
  final String status;
  final String? error;
}

/// Optional, one explicitly selected saved connection per Android installation.
/// Native encrypted storage is the source of truth. Startup never requests
/// permission, registers a distributor, or blocks credential hydration.
class MobilePushService extends ChangeNotifier with WidgetsBindingObserver {
  MobilePushService({
    MethodChannel? channel,
    DashboardClient Function(SavedConnection)? clientFactory,
    bool? supported,
    AppLocalizations? strings,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _clientFactory = clientFactory ?? _dashboard,
       _providedStrings = strings,
       supported =
           !isParkedAutomotive &&
           (supported ??
               (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) {
    status = _strings.off;
  }
  static const channelName = 'com.hermesagent.hermes_android/mobile_push';
  static final shared = MobilePushService();
  final MethodChannel _channel;
  final DashboardClient Function(SavedConnection) _clientFactory;
  final AppLocalizations? _providedStrings;
  AppLocalizations get _strings => _providedStrings ?? serviceStrings;
  final bool supported;
  ConnectionManager? _manager;
  Future<void>? _initialization;
  Map<String, dynamic> _state = {};
  Map<String, dynamic>? _tap;
  Future<void>? _flight;
  bool _dirty = false;
  bool _closed = false;
  int _epoch = 0;
  String? _enablingConnection;
  bool get enabling => _enablingConnection != null;
  String get pendingConnectionId => _enablingConnection ?? '';
  late String status;
  String? error;
  List<Map<String, dynamic>> events = [];
  String get connectionId => _state['connection'] as String? ?? '';
  bool get enabled => _state['enabled'] == true;
  bool get active => enabled && _state['active'] == true;
  String get sessionScope => _state['session_scope'] as String? ?? 'explicit';
  List<String> get sessionIds =>
      List<String>.from(_state['sessions'] as List? ?? []);
  List<String> get groupRooms => enabled
      ? List<String>.from(_state['group_rooms'] as List? ?? [])
      : const [];
  bool get groupIdle => enabled && _state['group_idle'] == true;
  bool get hasPendingTap => _tap != null;
  int get pendingRevocations => (_state['revocations'] as List? ?? []).length;

  /// Whether the bound server advertised opt-in previews; null = not checked.
  bool? serverPreviews;
  // "installation:generation:value" last confirmed by the server.
  String? _previewSync;
  String? _previewCapsKey;
  bool? _lastPreviewChoice;

  static DashboardClient _dashboard(SavedConnection c) =>
      DashboardClient.fromConnection(c);

  /// Legacy local-only scope for existing draft journals. This value is never
  /// put in a notification or approval payload; keeping it stable avoids
  /// orphaning on-device drafts when the exported authority binding changes.
  static String recoveryBinding(SavedConnection c) => sha256
      .convert(
        utf8.encode(
          jsonEncode({
            ...c.toMap(),
            'api_key': c.apiKey,
            'dashboard_password': c.dashboardPassword,
            if (c.clientCertificate != null)
              'client_key_password': c.clientCertificate!.privateKeyPassword,
          }),
        ),
      )
      .toString();

  /// What a push or approval binding commits to: the connection's
  /// id and authority (origin, prefixes, routing, profile, sign-in shape and
  /// client certificate) and its credentials, custom headers and deployment
  /// token included. Cosmetic and unrelated
  /// settings (the label, the reconnect preference) are left out, so editing
  /// them keeps approvals; any credential or authority change revokes them.
  @visibleForTesting
  static Map<String, dynamic> bindingFields(SavedConnection c) => {
    'v': 2,
    ...(c.toMap()
      ..remove('label')
      ..remove('fleet_reconnect')),
    'api_key': c.apiKey,
    'dashboard_password': c.dashboardPassword,
    if (c.clientCertificate != null)
      'client_key_password': c.clientCertificate!.privateKeyPassword,
    // Secure-store-only transport credentials: an operator header or a
    // deployment token change is a credential change too.
    if (c.customHeaders.isNotEmpty)
      'custom_headers': [
        for (final name in (c.customHeaders.keys.toList()..sort()))
          [name, c.customHeaders[name]],
      ],
    if (c.deploymentToken != null) 'deployment_token': c.deploymentToken,
  };

  /// HMAC-SHA256 of [bindingFields] under the per-install [PushBindingKey]:
  /// an exported binding no longer lets anyone test guesses of the
  /// credentials offline, and a binding written before this keyed form (an
  /// unkeyed SHA-256) never matches, so it fails closed.
  static String binding(SavedConnection c) => Hmac(
    sha256,
    PushBindingKey.current,
  ).convert(utf8.encode(jsonEncode(bindingFields(c)))).toString();
  SavedConnection? _connection(String id) =>
      _manager?.getConnections().where((c) => c.id == id).firstOrNull;

  Future<bool> _refreshCredentialCache(String id) async {
    final manager = _manager;
    final mutation = ConnectionMutationBarrier.capture(id);
    if (!ConnectionMutationBarrier.isCurrent(id, mutation)) return false;
    await manager?.refreshConnectionCredentials(id);
    return !_closed &&
        identical(manager, _manager) &&
        ConnectionMutationBarrier.isCurrent(id, mutation);
  }

  Future<Map<String, dynamic>> _call(
    String method, [
    Map<String, dynamic>? args,
  ]) async => Map<String, dynamic>.from(
    await _channel.invokeMapMethod<String, dynamic>(method, args) ?? {},
  );

  Future<void> initialize(ConnectionManager manager) {
    _manager = manager;
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    if (!supported) {
      status = _strings.rel_svc_push_status_android_only;
      return;
    }
    // Do not briefly overwrite a persisted disabled native preference with
    // Dart's startup defaults while the root's preference hydration is pending.
    await NotificationPrefsStore.load();
    if (_closed) return;
    WidgetsBinding.instance.addObserver(this);
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await refresh();
    });
    notificationPrefs.addListener(_preferencesChanged);
    await syncPreferences(notificationPrefs.value);
    await refresh();
  }

  void _preferencesChanged() {
    final prefs = notificationPrefs.value;
    unawaited(syncPreferences(prefs));
    final changed =
        _lastPreviewChoice != null && _lastPreviewChoice != prefs.pushPreviews;
    _lastPreviewChoice = prefs.pushPreviews;
    // Tell the server promptly; native display already follows the switch.
    if (changed && active) unawaited(refresh());
  }

  static Map<String, dynamic> _previewArgs(NotificationPrefs prefs) => {
    'previews': prefs.pushPreviews,
    'lock_previews': prefs.pushLockScreen,
  };

  /// Explicit parity hook for the app's current master/per-kind preferences.
  /// Await this when settings change so headless delivery uses the same policy.
  /// Consent is separately revoked immediately by [disable], not by a toggle
  /// that only suppresses local notifications.
  Future<void> syncPreferences(NotificationPrefs prefs) async {
    if (!supported || _closed) return;
    _lastPreviewChoice ??= prefs.pushPreviews;
    try {
      await _call('preferences', {
        ..._previewArgs(prefs),
        'master': prefs.enabled,
        'kinds': [
          'group_message',
          'group_idle',
          if (prefs.kindEnabled(HermesNotificationKind.turnDone)) 'turn_done',
          if (prefs.kindEnabled(HermesNotificationKind.turnError)) 'turn_error',
          if (prefs.kindEnabled(HermesNotificationKind.input)) ...[
            'input',
            'input_resolved',
          ],
        ],
      });
    } catch (_) {
      error = _strings.rel_svc_push_native_prefs_sync_failed;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  Future<List<String>> distributors() async {
    if (!supported) return [];
    return List<String>.from(
      await _channel.invokeListMethod<String>('distributors') ?? [],
    );
  }

  Future<List<Map<String, dynamic>>> transportOptions() async {
    if (!supported) return [];
    final options =
        await _channel.invokeListMethod<dynamic>('transportOptions') ?? [];
    return options
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  /// Explicit consent to the server's continuously authorized sessions. Never
  /// broadens persisted legacy allowlists or enrolls on startup.
  Future<void> enableAutomatic(
    SavedConnection connection, {
    String? distributor,
  }) => _enable(connection, distributor ?? 'automatic', const [], 'authorized');

  Future<void> enable(
    SavedConnection connection,
    String distributor,
    List<String> sessions,
  ) async {
    final List<String> ids;
    try {
      ids = MobilePushApi.validateSessionIds(sessions, localizations: _strings);
    } on StateError catch (e) {
      // The settings surface reads this safe, local validation message rather
      // than exposing platform/server exception bodies that may contain secrets.
      error = e.message;
      if (!_closed) notifyListeners();
      rethrow;
    }
    return _enable(connection, distributor, ids, 'explicit');
  }

  Future<void> _enable(
    SavedConnection connection,
    String distributor,
    List<String> ids,
    String scope, {
    List<String> rooms = const [],
    bool idle = false,
  }) async {
    if (!supported || _manager == null) {
      throw StateError(_strings.rel_svc_push_choose_android_connection);
    }
    final epoch = ++_epoch;
    final mutationEpoch = ConnectionMutationBarrier.capture(connection.id);
    final fingerprint = binding(connection);
    bool current() =>
        !_closed &&
        epoch == _epoch &&
        ConnectionMutationBarrier.isCurrent(connection.id, mutationEpoch) &&
        _connection(connection.id) != null &&
        binding(_connection(connection.id)!) == fingerprint;
    // A new opt-in started during an edit must not queue old consent to run
    // after that edit, even if the saved metadata still looks unchanged.
    if (_closed ||
        !ConnectionMutationBarrier.isCurrent(connection.id, mutationEpoch)) {
      return;
    }
    _enablingConnection = connection.id;
    final client = _clientFactory(connection);
    error = null;
    status = _strings.rel_svc_push_status_checking_authorization;
    notifyListeners();
    try {
      if (!await _refreshCredentialCache(connection.id) || !current()) return;
      await _manager!.finishPendingMobilePushChanges();
      if (!current()) return;
      final ticket = await _call('connectionFence', {
        'connection': connection.id,
      });
      // A replacement engine may hydrate before abandoned native writes drain.
      // This ticket is unavailable until the engine-owned drain completes. Now
      // refresh metadata/secrets without waiting behind an unrelated live list
      // owner. A subsequent BEGIN still invalidates this exact enable ticket.
      await _manager!.refreshMobilePushBinding(connection.id);
      if (!current()) return;
      final caps = await MobilePushApi(client, localizations: _strings)
          .capabilities(
            authorized: scope == 'authorized',
            groups: rooms.isNotEmpty,
          );
      if (!current()) return;
      serverPreviews = MobilePushApi.supportsPreviews(caps);
      for (final room in rooms) {
        await MobilePushApi(client).groupAccess(room);
        if (!current()) return;
      }
      final permission =
          await _channel.invokeMethod<bool>('permission') == true;
      if (!current()) return;
      if (!permission) {
        throw StateError(
          'Allow Android notifications before enabling mobile push.',
        );
      }
      final prefs = notificationPrefs.value;
      final state = await _call('enable', {
        'connection_fence': ticket['connection_fence'],
        'connection': connection.id,
        'connection_metadata': _manager!.mobilePushConsentMetadata(
          connection.id,
        ),
        'binding': fingerprint,
        'distributor': distributor,
        'sessions': ids,
        'session_scope': scope,
        'group_rooms': rooms,
        'group_idle': idle,
        'vapid': caps['vapid_public_key'],
        ..._previewArgs(prefs),
        'master': prefs.enabled,
        'kinds': [
          'group_message',
          'group_idle',
          if (prefs.kindEnabled(HermesNotificationKind.turnDone)) 'turn_done',
          if (prefs.kindEnabled(HermesNotificationKind.turnError)) 'turn_error',
          if (prefs.kindEnabled(HermesNotificationKind.input)) ...[
            'input',
            'input_resolved',
          ],
        ],
      });
      if (!current()) return;
      _state = state;
    } catch (e) {
      if (current()) {
        // A connector error can occur after native consent was durably stored.
        // Reflect that authority so Disable is still visible and effective.
        try {
          final live = await _call('snapshot');
          if (current()) _state = live;
        } catch (_) {
          /* preserve original, non-secret error below */
        }
      }
      if (current()) {
        status = _strings.release_core_cloud_status_error;
        error = _message(e, _strings);
        notifyListeners();
      }
      rethrow;
    } finally {
      client.close();
      if (epoch == _epoch) {
        _enablingConnection = null;
        if (!_closed) notifyListeners();
      }
    }
    if (current()) await refresh();
  }

  /// New explicit consent goes through the original encrypted handshake. Never
  /// widen a legacy session allowlist or mutate an active generation in place.
  Future<void> configureGroups(
    SavedConnection connection,
    List<String> rooms, {
    bool idle = false,
  }) async {
    if (rooms.length > 128 ||
        rooms.toSet().length != rooms.length ||
        rooms.any((id) => !MobilePushApi.validIdentifier(id, maxLength: 128)) ||
        (idle && rooms.isEmpty)) {
      throw const FormatException('Invalid room selection');
    }
    if (enabled && connectionId != connection.id) {
      throw StateError('Different push account');
    }
    final startEpoch = _epoch;
    final mutation = ConnectionMutationBarrier.capture(connection.id);
    final fingerprint = binding(connection);
    bool current() =>
        !_closed &&
        _epoch == startEpoch &&
        ConnectionMutationBarrier.isCurrent(connection.id, mutation) &&
        _connection(connection.id) != null &&
        binding(_connection(connection.id)!) == fingerprint;
    if (!current()) return;
    final ids = sessionIds;
    final distributor = _state['distributor'] as String? ?? 'automatic';
    final scope = enabled ? sessionScope : 'authorized';
    // Unsupported servers fail before revoking an existing ordinary binding.
    final client = _clientFactory(connection);
    try {
      await MobilePushApi(client).capabilities(
        authorized: scope == 'authorized',
        groups: rooms.isNotEmpty,
      );
      if (!current()) return;
      for (final room in rooms) {
        await MobilePushApi(client).groupAccess(room);
        if (!current()) return;
      }
    } finally {
      client.close();
    }
    if (!current()) return;
    if (enabled) {
      await disable();
      if (_closed ||
          _epoch != startEpoch + 1 ||
          !ConnectionMutationBarrier.isCurrent(connection.id, mutation) ||
          _connection(connection.id) == null ||
          binding(_connection(connection.id)!) != fingerprint) {
        return;
      }
    }
    await _enable(
      connection,
      distributor,
      ids,
      scope,
      rooms: rooms,
      idle: idle,
    );
  }

  bool _validEventTarget(
    Map<String, dynamic> event,
    Map<String, dynamic> state,
  ) {
    if (event['kind'] == 'group_message' || event['kind'] == 'group_idle') {
      final room = event['room_id'];
      return event['session_id'] == null &&
          MobilePushApi.validIdentifier(room, maxLength: 128) &&
          (state['group_rooms'] as List? ?? []).contains(room) &&
          (event['kind'] != 'group_idle' || state['group_idle'] == true);
    }
    return event['room_id'] == null &&
        MobilePushApi.validIdentifier(event['session_id']);
  }

  /// Invalidates in-flight Dart callbacks synchronously; native consent, queued
  /// hints and notifications are revoked before attempting authenticated DELETE.
  Future<void> disable() async {
    ++_epoch;
    _enablingConnection = null;
    _tap = null;
    events = [];
    serverPreviews = null;
    _previewSync = null;
    _previewCapsKey = null;
    status = _strings.off;
    error = null;
    notifyListeners();
    if (!supported || _closed) return;
    try {
      _state = await _call('disable');
    } catch (_) {
      error = _strings.rel_svc_push_revoke_persist_failed;
      notifyListeners();
      rethrow;
    }
    await refresh();
  }

  /// Read-only server check while off: never requests permission or registers.
  /// Results must be fenced by the caller's lifetime/operation/connection. They
  /// never change shared consent status/errors or invalidate its epoch.
  Future<MobilePushAvailability?> checkAvailability(
    SavedConnection connection,
  ) async {
    if (!supported || _closed || enabled || enabling) return null;
    final epoch = _epoch;
    final fingerprint = binding(connection);
    final mutation = ConnectionMutationBarrier.capture(connection.id);
    bool current() =>
        !_closed &&
        epoch == _epoch &&
        !enabled &&
        !enabling &&
        ConnectionMutationBarrier.isCurrent(connection.id, mutation) &&
        _connection(connection.id) != null &&
        binding(_connection(connection.id)!) == fingerprint;
    final client = _clientFactory(connection);
    try {
      if (!await _refreshCredentialCache(connection.id) || !current()) {
        return null;
      }
      final caps = await MobilePushApi(
        client,
        localizations: _strings,
      ).capabilities(authorized: true);
      if (current()) serverPreviews = MobilePushApi.supportsPreviews(caps);
      return current()
          ? MobilePushAvailability._(
              _strings.rel_svc_push_status_off_api_ready,
              null,
            )
          : null;
    } catch (e) {
      return current()
          ? MobilePushAvailability._(
              _strings.release_core_cloud_status_error,
              _message(e, _strings),
            )
          : null;
    } finally {
      client.close();
    }
  }

  Future<void> retry() async {
    if (!supported || _closed) return;
    final epoch = _epoch;
    try {
      if (enabled && (_state['endpoint'] == null || _state['error'] != null)) {
        await _call('retryDistributor');
      }
      await refresh();
    } catch (e) {
      if (!_closed && epoch == _epoch) {
        error = _message(e, _strings);
        status = _strings.release_core_cloud_status_error;
        notifyListeners();
      }
      rethrow;
    }
  }

  /// Single flight with a dirty tail: a challenge arriving during PUT is not
  /// lost, and disable/renewal invalidates every subsequent async continuation.
  Future<void> refresh() {
    if (!supported || _closed) return Future.value();
    _dirty = true;
    if (_flight != null) return _flight!;
    final flight = _drain();
    _flight = flight;
    flight.whenComplete(() {
      if (identical(_flight, flight)) _flight = null;
      if (_dirty && !_closed) unawaited(refresh());
    }).ignore();
    return flight;
  }

  Future<void> _drain() async {
    while (_dirty && !_closed) {
      _dirty = false;
      final epoch = _epoch;
      try {
        await _refresh();
      } catch (e) {
        // An uncertain handshake is journalled natively. Do not let callbacks
        // queued by its challenge cause a tight rotate/PUT/fail loop. A later
        // foreground/manual refresh recovers it; a newer consent epoch still
        // gets its queued pass (e.g. disable while the old request failed).
        if (epoch != _epoch) continue;
        if (_dirty && !_closed) {
          try {
            final live = await _call('snapshot');
            // Do hand off to a newer native authority (endpoint renewal or
            // revocation), rather than suppressing its queued foreground pass.
            if (epoch != _epoch ||
                live['nonce'] != _state['nonce'] ||
                live['revision'] != _state['revision'] ||
                live['enabled'] != _state['enabled']) {
              continue;
            }
          } catch (_) {
            /* Keep the durable intent for a later explicit retry. */
          }
        }
        _dirty = false;
        if (!_closed && epoch == _epoch) {
          error = _message(e, _strings);
          status = _strings.release_core_cloud_status_error;
          notifyListeners();
        }
      }
    }
  }

  Future<bool> _current(Map<String, dynamic> expected, int epoch) async {
    if (_closed || epoch != _epoch) return false;
    final live = await _call('snapshot');
    if (_closed || epoch != _epoch) return false;
    if (!await _refreshCredentialCache(
          expected['connection'] as String? ?? '',
        ) ||
        _closed ||
        epoch != _epoch) {
      return false;
    }
    if (live['enabled'] != true) return false;
    try {
      MobilePushApi.sessionScope(live);
    } on FormatException {
      return false;
    }
    final c = _connection(expected['connection'] as String? ?? '');
    return c != null &&
        !ConnectionMutationBarrier.isPending(c.id) &&
        binding(c) == expected['binding'] &&
        live['enabled'] == true &&
        live['installation'] == expected['installation'] &&
        live['nonce'] == expected['nonce'] &&
        live['generation'] == expected['generation'] &&
        (live['session_scope'] ?? 'explicit') ==
            (expected['session_scope'] ?? 'explicit') &&
        live['revision'] == expected['revision'];
  }

  Future<void> _refresh() async {
    final epoch = _epoch;
    final snapshot = await _call('snapshot');
    if (_closed || epoch != _epoch) return;
    _state = snapshot;
    // Retry recorded failed revokes, but never against changed credentials or a
    // different origin/profile. Such records remain visibly pending.
    for (final raw in snapshot['revocations'] as List? ?? []) {
      final item = Map<String, dynamic>.from(raw as Map);
      if (!await _refreshCredentialCache(item['connection'] as String)) {
        continue;
      }
      if (_closed || epoch != _epoch) return;
      final c = _connection(item['connection'] as String);
      if (c == null ||
          ConnectionMutationBarrier.isPending(c.id) ||
          binding(c) != item['binding']) {
        continue;
      }
      final client = _clientFactory(c);
      try {
        await MobilePushApi(client).revoke(item['installation'] as String);
        if (_closed || epoch != _epoch) return;
        final revoked = await _call('revoked', {
          'revokedInstallation': item['installation'],
        });
        if (_closed || epoch != _epoch) return;
        _state = revoked;
      } catch (_) {
        /* durable record retained for next foreground retry */
      } finally {
        client.close();
      }
    }
    if (!enabled) {
      status = pendingRevocations > 0
          ? _strings.rel_svc_push_status_off_revoke_pending
          : _strings.off;
      notifyListeners();
      return;
    }
    if (!await _refreshCredentialCache(connectionId)) return;
    if (_closed || epoch != _epoch) return;
    final connection = _connection(connectionId);
    if (connection != null &&
        ConnectionMutationBarrier.isPending(connection.id)) {
      return;
    }
    if (connection == null || binding(connection) != snapshot['binding']) {
      // A removed/edited account cannot retain authority from a former login.
      ++_epoch;
      _tap = null;
      _state = await _call('disable');
      status = _strings.rel_svc_push_status_off_connection_changed;
      notifyListeners();
      return;
    }
    final client = _clientFactory(connection);
    final api = MobilePushApi(client, localizations: _strings);
    var state = snapshot;
    try {
      MobilePushApi.sessionScope(state);
      if (state['error'] != null) throw StateError(state['error'] as String);
      if (state['endpoint'] == null) {
        status = _strings.rel_svc_push_status_pending_endpoint;
        notifyListeners();
        return;
      }
      if (state['active'] != true && _needsRegistrationRecovery(state)) {
        if (!await _current(state, epoch)) return;
        // Atomic native rotation retains ONLY already-consented account/scope
        // and endpoint keys. It invalidates old proofs/taps before any new PUT.
        state = await _call('recoverRegistration', state);
        if (!await _current(state, epoch)) return;
        _state = state;
        _tap = null;
        events = [];
      }
      if (state['generation'] == 0) {
        status = _strings.rel_svc_push_status_registering;
        notifyListeners();
        if (!await _current(state, epoch)) return;
        // The durable native revision travels in this PUT. The server compares
        // it inside its write transaction, not at request/DNS admission, so a
        // superseded pre-commit handler cannot replace a recovered authority.
        // Write-ahead intent must survive process death after server commit but
        // before the response/generation can reach native encrypted storage.
        state = await _call('beginRegistration', state);
        if (!await _current(state, epoch)) return;
        final response = await api.register(state);
        if (!await _current(state, epoch)) return;
        final generation = response['generation'];
        if (generation is! int ||
            generation <= 0 ||
            response['status'] != 'pending' ||
            response['registration_nonce'] != state['nonce'] ||
            response['registration_revision'] != state['revision']) {
          throw const FormatException('Invalid registration response.');
        }
        state = await _call('generation', {...state, 'generation': generation});
        if (!await _current(state, epoch)) return;
        _state = state;
      }
      if (state['active'] != true) {
        final live = await _call('snapshot');
        if (!await _current(state, epoch)) return;
        final challenges = live['challenges'] as List? ?? [];
        for (final raw in challenges) {
          final hint = Map<String, dynamic>.from(raw as Map);
          if (hint['generation'] != state['generation'] ||
              hint['registration_nonce'] != state['nonce'] ||
              hint['expires_at'] is! int ||
              (hint['expires_at'] as int) <=
                  DateTime.now().millisecondsSinceEpoch ~/ 1000) {
            continue;
          }
          state = await _call('beginConfirmation', state);
          if (!await _current(state, epoch)) return;
          final response = await api.confirm(
            state['installation'] as String,
            state['generation'] as int,
            hint['challenge'] as String,
          );
          if (!await _current(state, epoch)) return;
          if (response['status'] != 'active' ||
              response['generation'] is! int ||
              response['generation'] != state['generation']) {
            throw const FormatException('Server did not confirm activation.');
          }
          state = await _call('activate', state);
          if (!await _current(state, epoch)) return;
          _state = state;
          break;
        }
      }
      status = state['active'] == true
          ? _strings.active
          : _strings.rel_svc_push_status_pending_challenge;
      error = null;
      if (state['active'] == true) {
        // Discard old routable data before fetching; a bad later page must not
        // leave a previous authenticated reconciliation usable for stale taps.
        events = [];
        final List<Map<String, dynamic>> reconciled;
        try {
          reconciled = await _events(api, state, epoch);
        } catch (_) {
          _tap = null;
          rethrow;
        }
        if (!await _current(state, epoch)) return;
        events = reconciled;
        await _syncServerPreviews(api, state, epoch);
        if (!await _current(state, epoch)) return;
        final rawTap = await _channel.invokeMapMethod<String, dynamic>(
          'takeTap',
        );
        if (!await _current(state, epoch)) return;
        if (rawTap != null) _tap = Map<String, dynamic>.from(rawTap);
      }
      notifyListeners();
    } finally {
      client.close();
    }
  }

  /// Mirrors the device switch onto the active server generation. Failure is
  /// not fatal: the phone still drops any text while previews are off here.
  Future<void> _syncServerPreviews(
    MobilePushApi api,
    Map<String, dynamic> state,
    int epoch,
  ) async {
    final wanted = notificationPrefs.value.pushPreviews;
    final key = '${state['installation']}:${state['generation']}';
    try {
      // Read support once per generation, so Settings can offer the switch
      // (or its update note) even while previews are still off.
      if (_previewCapsKey != key) {
        final caps = await api.capabilities(
          authorized: MobilePushApi.sessionScope(state) == 'authorized',
        );
        if (!await _current(state, epoch)) return;
        serverPreviews = MobilePushApi.supportsPreviews(caps);
        _previewCapsKey = key;
      }
      if (serverPreviews != true || _previewSync == '$key:$wanted') return;
      // A new server generation starts with previews off: nothing to undo.
      if (!wanted && _previewSync?.startsWith('$key:') != true) {
        _previewSync = '$key:false';
        return;
      }
      await api.setPreviews(
        state['installation'] as String,
        state['generation'] as int,
        wanted,
      );
      if (!await _current(state, epoch)) return;
      _previewSync = '$key:$wanted';
    } catch (_) {
      /* retried on the next foreground reconciliation */
    }
  }

  bool _needsRegistrationRecovery(Map<String, dynamic> state) {
    if (state['registration_attempt'] == true ||
        state['confirmation_attempt'] == true) {
      return true;
    }
    if (state['generation'] == 0) return false;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    var hasLiveProof = false;
    for (final raw in state['challenges'] as List? ?? []) {
      final hint = Map<String, dynamic>.from(raw as Map);
      if (hint['generation'] != state['generation'] ||
          hint['registration_nonce'] != state['nonce'] ||
          hint['expires_at'] is! int) {
        continue;
      }
      if ((hint['expires_at'] as int) <= now) return true;
      hasLiveProof = true;
    }
    // A proof may never arrive (or native may discard an already-expired one).
    // The local wait ceiling is durable, not a timer reset by every app launch.
    final until = state['pending_until'];
    if (until is int) return until <= now;
    // Migrate pre-journal pending registrations without discarding a usable
    // encrypted proof. No proof and no deadline otherwise means infinite Pending.
    return !hasLiveProof;
  }

  Future<List<Map<String, dynamic>>> _events(
    MobilePushApi api,
    Map<String, dynamic> state,
    int epoch,
  ) async {
    var cursor = '0';
    final result = <String, Map<String, dynamic>>{};
    final visited = <String>{};
    // Cursor paging, never a latest-100 window used as deletion/completion proof.
    for (var page = 0; page < 100; page++) {
      if (!visited.add(cursor)) {
        throw const FormatException('Event cursor did not advance.');
      }
      final response = await api.events(cursor, state: state);
      if (!await _current(state, epoch)) return [];
      if (response['events'] is! List || response['has_more'] is! bool) {
        throw const FormatException('Invalid events response.');
      }
      for (final raw in response['events'] as List) {
        if (raw is! Map) continue;
        final event = Map<String, dynamic>.from(raw);
        if (!MobilePushApi.validIdentifier(event['event_id'], maxLength: 256) ||
            !_validEventTarget(event, state) ||
            (event['room_id'] == null &&
                MobilePushApi.sessionScope(state) == 'explicit' &&
                !(state['sessions'] as List).contains(event['session_id'])) ||
            !const [
              'group_message',
              'group_idle',
              'turn_done',
              'turn_error',
              'input',
              'input_resolved',
            ].contains(event['kind']) ||
            event['expires_at'] is! num ||
            (event['expires_at'] as num) <=
                DateTime.now().millisecondsSinceEpoch / 1000) {
          continue;
        }
        result[event['event_id'] as String] = event;
      }
      if (response['has_more'] == false) return result.values.toList();
      cursor = '${response['next_cursor']}';
    }
    throw StateError(
      'Event reconciliation incomplete; retry after the server backlog is reduced.',
    );
  }

  /// Called by root on service changes/resume. Resolves only through the
  /// authenticated event feed; no arbitrary URL, message body, or auto-approval.
  Future<MobilePushRoute?> takePendingNotificationRoute() async {
    final tap = _tap;
    _tap = null;
    if (tap == null) return null;
    final state = Map<String, dynamic>.from(_state);
    final epoch = _epoch;
    if (tap['nonce'] != state['nonce'] ||
        tap['revision'] != state['revision'] ||
        tap['generation'] != state['generation'] ||
        tap['expires_at'] is! num ||
        (tap['expires_at'] as num) <=
            DateTime.now().millisecondsSinceEpoch / 1000 ||
        !await _current(state, epoch)) {
      return null;
    }
    final event = events
        .where((e) => e['event_id'] == tap['event_id'])
        .firstOrNull;
    final connection = _connection(state['connection'] as String);
    if (event == null ||
        connection == null ||
        !notificationPrefs.value.enabled ||
        !_kindEnabled(event['kind'])) {
      return null;
    }
    return MobilePushRoute(
      connection,
      event['session_id'] as String? ?? '',
      event['event_id'] as String,
      {
        for (final key in [
          'connection',
          'binding',
          'installation',
          'nonce',
          'generation',
          'revision',
          'session_scope',
        ])
          key: state[key],
        if (event['room_id'] != null) 'room_id': event['room_id'],
        'route_kind': event['kind'],
        'route_expires_at': event['expires_at'],
      },
    );
  }

  bool _kindEnabled(Object? kind) => switch (kind) {
    'group_message' => groupRooms.isNotEmpty,
    'group_idle' => groupRooms.isNotEmpty && groupIdle,
    'turn_done' => notificationPrefs.value.kindEnabled(
      HermesNotificationKind.turnDone,
    ),
    'turn_error' => notificationPrefs.value.kindEnabled(
      HermesNotificationKind.turnError,
    ),
    'input' || 'input_resolved' => notificationPrefs.value.kindEnabled(
      HermesNotificationKind.input,
    ),
    _ => false,
  };
  Future<bool> isRouteCurrent(MobilePushRoute route) async {
    final current = await _current(route.authority, _epoch);
    if (current && route.roomId != null) {
      final client = _clientFactory(route.connection);
      final epoch = _epoch;
      try {
        final fresh = await _events(MobilePushApi(client), _state, epoch);
        if (!fresh.any(
              (event) =>
                  event['event_id'] == route.eventId &&
                  event['room_id'] == route.roomId,
            ) ||
            !await _current(route.authority, epoch)) {
          return false;
        }
      } catch (_) {
        return false;
      } finally {
        client.close();
      }
    }
    return current &&
        notificationPrefs.value.enabled &&
        _kindEnabled(route.authority['route_kind']) &&
        (route.authority['route_expires_at'] as num) >
            DateTime.now().millisecondsSinceEpoch / 1000;
  }

  static String _message(Object error, AppLocalizations strings) {
    if (error is StateError &&
        error.message ==
            'Allow Android notifications before enabling mobile push.') {
      return strings.rel_svc_push_allow_android_notifications_retry;
    }
    if (error is FormatException) {
      return strings.rel_svc_push_plugin_invalid;
    }
    if (error is PlatformException) {
      if (error.code == 'push_transport_unavailable') {
        return strings.rel_svc_push_transport_unavailable;
      }
      if (error.code == 'push_transport_choice') {
        return strings.rel_svc_push_transport_choice;
      }
      if (error.code == 'push_transport_missing') {
        return strings.rel_svc_push_transport_missing;
      }
    }
    if (error is DashboardHttpException) {
      if (error.statusCode == 404) {
        return strings.rel_svc_push_companion_unavailable;
      }
      if (error.statusCode == 401 || error.statusCode == 403) {
        return strings.rel_svc_push_server_denied;
      }
    }
    // Never surface server/platform exception bodies (endpoint/auth secrets).
    return strings.rel_svc_push_not_ready;
  }

  @override
  void dispose() {
    _closed = true;
    ++_epoch;
    notificationPrefs.removeListener(_preferencesChanged);
    WidgetsBinding.instance.removeObserver(this);
    _channel.setMethodCallHandler(null);
    super.dispose();
  }
}
