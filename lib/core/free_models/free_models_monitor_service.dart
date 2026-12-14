import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../nextgen/nextgen_preferences.dart';
import '../l10n/l10n.dart' show resolvePreferredLocale;
import '../parked_automotive.dart';
import '../services/android_user_ca_store.dart';
import '../services/connection_manager.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/gateway_fleet.dart';
import '../services/notification_prefs.dart';
import '../services/turn_notification_service.dart';
import 'free_models_adapters.dart';
import 'free_models_assignments.dart';
import 'free_models_diff.dart';
import 'free_models_models.dart';
import 'free_models_store.dart';

/// Platform bridge to native Android `JobScheduler` and iOS `BGAppRefreshTask`.
abstract final class FreeModelsBackgroundBridge {
  static const MethodChannel channel = MethodChannel(
    'com.hermesagent.ares/free_models_bg',
  );

  static bool get supportsNativeScheduler =>
      !kIsWeb &&
      !isParkedAutomotive &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<bool> schedulePeriodic({int intervalMinutes = 60}) async {
    if (!supportsNativeScheduler) return false;
    try {
      return await channel.invokeMethod<bool>('schedulePeriodic', {
            'intervalMinutes': intervalMinutes,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> cancelPeriodic() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return false;
    }
    try {
      return await channel.invokeMethod<bool>('cancelPeriodic') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> isScheduled() async {
    if (!supportsNativeScheduler) return false;
    try {
      return await channel.invokeMethod<bool>('isScheduled') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> completeJob({required bool success}) async {
    try {
      await channel.invokeMethod<void>('completeJob', {'success': success});
    } on MissingPluginException {
      // Foreground or test environment without job wrapper.
    } on PlatformException {
      // Ignore best-effort completion signal errors.
    }
  }
}

typedef FreeModelsCatalogFetcher =
    Future<CatalogAdapterFetchResult> Function(
      FreeModelsCatalogAdapter adapter,
    );

typedef FreeModelsInventoryCollector =
    Future<FreeModelsInventorySnapshot> Function(
      SavedConnection connection,
      SharedPreferences prefs,
    );

/// Coordinates periodic/resume/manual free-models checks, durable baselines,
/// assignment tracking, and OS notification dispatch.
class FreeModelsMonitorService extends ChangeNotifier {
  FreeModelsMonitorService({
    required SharedPreferences prefs,
    TurnNotificationService? notifications,
    FreeModelsCatalogFetcher? catalogFetcher,
    FreeModelsInventoryCollector? inventoryCollector,
    this._publicHttpClient,
    this._periodicInterval = defaultInterval,
    this._minRemovalSeparation = FreeModelsDiffEngine.defaultRemovalSeparation,
    Future<bool> Function(int intervalMinutes)? onScheduleNative,
    Future<bool> Function()? onCancelNative,
    this._enableLifecycleTimers = true,
  }) : _prefs = prefs,
       _store = FreeModelsStore(prefs),
       _notifications = notifications ?? TurnNotificationService.shared,
       _customCatalogFetcher = catalogFetcher,
       _customInventoryCollector = inventoryCollector,
       _onScheduleNative =
           onScheduleNative ??
           ((minutes) => FreeModelsBackgroundBridge.schedulePeriodic(
             intervalMinutes: minutes,
           )),
       _onCancelNative =
           onCancelNative ?? FreeModelsBackgroundBridge.cancelPeriodic {
    _consentAccepted = _store.readCatalogConsent();
    _lastAlertsEnabled = anyAlertKindEnabled;
    notificationPrefs.addListener(_onPrefsChanged);
    ConnectionMutationBarrier.addListener(_onBarrierChanged);
  }

  static const Duration defaultInterval = Duration(minutes: 60);
  static const String _postedIdsKey = 'hermes_free_models_monitor.posted_ids';

  final SharedPreferences _prefs;
  final FreeModelsStore _store;
  final TurnNotificationService _notifications;
  final FreeModelsCatalogFetcher? _customCatalogFetcher;
  final FreeModelsInventoryCollector? _customInventoryCollector;
  final http.Client? _publicHttpClient;
  final Duration _periodicInterval;
  final Duration _minRemovalSeparation;
  final Future<bool> Function(int intervalMinutes) _onScheduleNative;
  final Future<bool> Function() _onCancelNative;
  final bool _enableLifecycleTimers;

  bool _disposed = false;
  bool _checking = false;
  bool _consentAccepted = false;
  bool _lastAlertsEnabled = false;
  int _optOutEpoch = 0;
  int _bindingEpoch = 0;
  MonitorScopeIdentity? _scope;
  SavedConnection? _connection;
  SavedConnection? Function()? _currentConnectionLookup;
  DashboardClient? _dashboardClient;
  ApiClient? _apiClient;
  BotRosterReader? _botReader;
  FreeModelsMonitorState? _state;
  Future<void>? _activeCheck;
  Future<void>? _scheduleTail;
  Timer? _desktopTimer;

  bool get checking => _checking;
  bool get consentAccepted => _consentAccepted;
  MonitorScopeIdentity? get scope => _scope;
  FreeModelsMonitorState? get state => _state;

  bool get anyAlertKindEnabled {
    final prefs = notificationPrefs.value;
    return prefs.enabled &&
        (prefs.kindEnabled(HermesNotificationKind.newFreeModels) ||
            prefs.kindEnabled(
              HermesNotificationKind.assignedFreeModelUnavailable,
            ));
  }

  /// Binds the monitor to the currently selected gateway connection and
  /// profile. Preserves strict scope isolation so switching connections,
  /// profiles, credentials, custom headers, or mTLS never cross-leaks.
  void bind({
    required SavedConnection connection,
    Object? gatewayIdentity,
    DashboardClient? dashboardClient,
    ApiClient? apiClient,
    BotRosterReader? readBots,
    SavedConnection? Function()? currentConnectionLookup,
    bool recordActiveScope = true,
  }) {
    final nextScope = MonitorScopeIdentity.fromConnection(
      connection,
      gatewayIdentity: gatewayIdentity,
      profileOverride: connection.gatewayProfile,
    );
    final changed = _scope == null || !_scope!.matches(nextScope);
    _scope = nextScope;
    _connection = connection;
    _dashboardClient = dashboardClient;
    _apiClient = apiClient;
    _botReader = readBots;
    _currentConnectionLookup = currentConnectionLookup;

    if (changed) {
      _bindingEpoch++;
      _activeCheck = null;
      _state = _store.readState(nextScope.scopeKey);
      if (recordActiveScope) {
        final binding = _bindingEpoch;
        unawaited(
          _store.saveActiveScopeKey(nextScope.scopeKey).then((ok) async {
            if (_disposed || binding != _bindingEpoch) return;
            if (ok) {
              await _syncBackgroundSchedule();
            } else {
              await _onCancelNative();
            }
          }),
        );
      }
      if (!_disposed) notifyListeners();
    } else if (_state == null) {
      _state = _store.readState(nextScope.scopeKey);
      if (!_disposed) notifyListeners();
    }
    if (!changed || !recordActiveScope) {
      unawaited(_syncBackgroundSchedule());
    }
  }

  /// Records explicit user consent for direct unauthenticated catalog GETs.
  Future<bool> acceptCatalogConsent() async {
    final ok = await _store.saveCatalogConsent(true);
    _consentAccepted = ok || _store.readCatalogConsent();
    if (!_disposed) notifyListeners();
    await _syncBackgroundSchedule();
    return _consentAccepted;
  }

  /// Updates [kind] preference, enforcing user-gesture permission request when
  /// enabling and immediate job/alert cancellation when disabling.
  Future<bool> setNotificationKindEnabled(
    HermesNotificationKind kind,
    bool enabled, {
    bool requestPermissionOnEnable = true,
  }) async {
    assert(
      kind == HermesNotificationKind.newFreeModels ||
          kind == HermesNotificationKind.assignedFreeModelUnavailable,
    );
    if (enabled && isParkedAutomotive) return false;
    if (!enabled) {
      _optOutEpoch++;
      await NotificationPrefsStore.setKind(kind, false);
      await _cancelAlertsForOptOut();
      return false;
    }

    // Enabling requires catalog privacy consent (if not already accepted) and
    // OS permission only on this explicit user gesture.
    if (!_consentAccepted) {
      await acceptCatalogConsent();
    }
    if (requestPermissionOnEnable) {
      await _notifications.ensureInitialized(requestPermission: true);
      await _notifications.refreshAuthorization();
    }
    // A fresh opt-in starts a silent baseline, not a backlog of changes made
    // while this kind was disabled. Invalidate an already-running old check.
    if (!notificationPrefs.value.kindEnabled(kind)) {
      _bindingEpoch++;
      _activeCheck = null;
      final scope = _scope;
      if (scope != null) {
        final cleared = await _withCommitLease(
          () => _store.clearState(scope.scopeKey),
        );
        if (!cleared) return false;
        _state = null;
      }
    }
    await NotificationPrefsStore.setKind(kind, true);
    await _syncBackgroundSchedule();
    return notificationPrefs.value.kindEnabled(kind) &&
        _notifications.permissionGranted;
  }

  /// Called by local model selectors when main/fallback/aux/bot/session model
  /// assignments change so assignment projections update without restart.
  Future<void> refreshAssignmentsOnly() async {
    final scope = _scope;
    final connection = _connection;
    if (_disposed || scope == null || connection == null) return;
    if (!scope.isStillActiveFor(
      (_currentConnectionLookup == null
          ? connection
          : _currentConnectionLookup!()),
    )) {
      return;
    }
    final binding = _bindingEpoch;
    final snapshot = await _collectInventory(connection);
    if (_disposed || binding != _bindingEpoch) return;
    if (!scope.isStillActiveFor(
      (_currentConnectionLookup == null
          ? connection
          : _currentConnectionLookup!()),
    )) {
      return;
    }

    await _withCommitLease(() async {
      if (_disposed ||
          binding != _bindingEpoch ||
          !scope.isStillActiveFor(
            _currentConnectionLookup == null
                ? connection
                : _currentConnectionLookup!(),
          )) {
        return false;
      }
      final current =
          _store.readState(scope.scopeKey) ??
          FreeModelsMonitorState(scopeKey: scope.scopeKey);
      final updated = FreeModelsMonitorState(
        scopeKey: scope.scopeKey,
        checkEpoch: current.checkEpoch,
        notificationRevision: current.notificationRevision,
        configuredProviders: snapshot.configuredProviders,
        baselines: current.baselines,
        assignments: snapshot.assignments,
        coverage: snapshot.coverage,
        lastCheckAtUtc: current.lastCheckAtUtc,
        lastSuccessfulCheckAtUtc: current.lastSuccessfulCheckAtUtc,
      );
      if (await _store.writeState(updated)) {
        _state = updated;
        return true;
      }
      return false;
    });
    if (!_disposed && binding == _bindingEpoch) notifyListeners();
  }

  Future<bool> _withCommitLease(Future<bool> Function() action) =>
      FreeModelsStore.synchronized(() async {
        final native = FreeModelsBackgroundBridge.supportsNativeScheduler;
        if (native) {
          try {
            if (await FreeModelsBackgroundBridge.channel.invokeMethod<bool>(
                  'acquireCommit',
                ) !=
                true) {
              return false;
            }
          } on PlatformException {
            return false;
          } on MissingPluginException {
            return false;
          }
        }
        try {
          await NotificationPrefsStore.settlePendingWrites();
          await _prefs.reload();
          return await action();
        } finally {
          if (native) {
            await FreeModelsBackgroundBridge.channel.invokeMethod<void>(
              'releaseCommit',
            );
          }
        }
      });

  /// Triggers a check when the app resumes if the cached snapshot is stale
  /// and monitoring notifications (or an already open page) are active.
  Future<void> checkOnResumeIfStale() async {
    if (_disposed || isParkedAutomotive || !_consentAccepted) return;
    if (!anyAlertKindEnabled) return;
    final last = _state?.lastSuccessfulCheckAtUtc;
    if (last != null &&
        DateTime.now().toUtc().difference(last) < _periodicInterval) {
      return;
    }
    await runCheck(manual: false);
  }

  /// Runs a bounded catalog + assignment check and diff for the active scope.
  Future<void> runCheck({bool manual = true}) {
    if (_disposed || isParkedAutomotive) return Future<void>.value();
    final scope = _scope;
    final connection = _connection;
    if (scope == null || connection == null) return Future<void>.value();
    if (!_consentAccepted) return Future<void>.value();
    if (_activeCheck != null) return _activeCheck!;

    final run = _runCheckImpl(
      scope: scope,
      connection: connection,
      manual: manual,
      bindingEpoch: _bindingEpoch,
      optOutEpoch: _optOutEpoch,
    );
    _activeCheck = run;
    return run.whenComplete(() {
      if (identical(_activeCheck, run)) _activeCheck = null;
    });
  }

  Future<void> _runCheckImpl({
    required MonitorScopeIdentity scope,
    required SavedConnection connection,
    required bool manual,
    required int bindingEpoch,
    required int optOutEpoch,
  }) async {
    _checking = true;
    final startedAt = DateTime.now().toUtc();
    if (!_disposed) notifyListeners();

    try {
      final inventory = await _collectInventory(connection);
      if (_disposed ||
          bindingEpoch != _bindingEpoch ||
          optOutEpoch != _optOutEpoch) {
        return;
      }
      if (!scope.isStillActiveFor(
        (_currentConnectionLookup == null
            ? connection
            : _currentConnectionLookup!()),
      )) {
        return;
      }

      // Deduplicate canonical supported providers configured on this gateway.
      final supportedByCanonical = <String, ConfiguredProviderMapping>{};
      for (final p in inventory.configuredProviders) {
        if (p.pricingSupported) {
          supportedByCanonical.putIfAbsent(p.canonicalProvider, () => p);
        }
      }

      // Fetch all supported provider catalogs in parallel with strict bounds.
      final fetchFutures = <String, Future<CatalogAdapterFetchResult>>{};
      for (final entry in supportedByCanonical.entries) {
        final adapter = FreeModelsAdapterRegistry.adapterFor(entry.key);
        if (adapter != null) {
          fetchFutures[entry.key] = _fetchCatalog(adapter);
        }
      }
      final fetched = <String, CatalogAdapterFetchResult>{};
      await Future.wait([
        for (final e in fetchFutures.entries)
          e.value.then((result) => fetched[e.key] = result),
      ]);

      // Re-validate scope, disposal, and opt-out epoch AFTER network awaits.
      if (_disposed || bindingEpoch != _bindingEpoch) return;
      if (!scope.isStillActiveFor(
        (_currentConnectionLookup == null
            ? connection
            : _currentConnectionLookup!()),
      )) {
        return;
      }

      final now = DateTime.now().toUtc();
      final pendingAlerts = <FreeModelAlertEvent>[];
      FreeModelsMonitorState? committedState;

      final persistedOk = await _withCommitLease(() async {
        // Reload shared preferences best-effort in case a background worker
        // updated baselines concurrently.
        try {
          await _prefs.reload();
        } catch (_) {}

        if (_disposed || bindingEpoch != _bindingEpoch) return false;
        if (!scope.isStillActiveFor(
          (_currentConnectionLookup == null
              ? connection
              : _currentConnectionLookup!()),
        )) {
          return false;
        }

        final rawNotificationPrefs = _prefs.getString(
          NotificationPrefsStore.storageKey,
        );
        final enrolledPrefs = rawNotificationPrefs == null
            ? NotificationPrefs.defaults
            : NotificationPrefs.fromJson(
                jsonDecode(rawNotificationPrefs) as Map<String, dynamic>,
              );
        final revision = enrolledPrefs.freeModelsRevision;
        final previousState =
            _store.readState(scope.scopeKey) ??
            FreeModelsMonitorState(scopeKey: scope.scopeKey);
        // An older network request may finish after a newer engine committed.
        if (previousState.lastCheckAtUtc?.isAfter(startedAt) == true) {
          return false;
        }
        final nextBaselines = Map<String, ProviderCatalogBaseline>.from(
          previousState.notificationRevision == revision
              ? previousState.baselines
              : const {},
        );
        var anyComplete = false;

        for (final entry in fetched.entries) {
          final canonical = entry.key;
          final result = entry.value;
          if (result.isComplete) anyComplete = true;
          final providerAssignments = inventory.assignments
              .where(
                (a) =>
                    a.canonicalProvider.toLowerCase() ==
                    canonical.toLowerCase(),
              )
              .toList(growable: false);
          final outcome = FreeModelsDiffEngine.applyFetch(
            scopeKey: scope.scopeKey,
            canonicalProvider: canonical,
            sourceUrl: result.sourceUrl,
            previousBaseline: previousState.notificationRevision == revision
                ? previousState.baselines[canonical]
                : null,
            fetchResult: result,
            providerAssignments: providerAssignments,
            coverage: inventory.coverage,
            nowUtc: now,
            minRemovalSeparation: _minRemovalSeparation,
          );
          nextBaselines[canonical] = outcome.nextBaseline;
          pendingAlerts.addAll(outcome.events);
        }

        final nextState = FreeModelsMonitorState(
          scopeKey: scope.scopeKey,
          checkEpoch: previousState.checkEpoch + 1,
          notificationRevision: revision,
          configuredProviders: inventory.configuredProviders,
          baselines: Map.unmodifiable(nextBaselines),
          assignments: inventory.assignments,
          coverage: inventory.coverage,
          lastCheckAtUtc: now,
          lastSuccessfulCheckAtUtc: anyComplete
              ? now
              : previousState.lastSuccessfulCheckAtUtc,
        );
        if (!await _store.writeState(nextState)) {
          return false;
        }

        // Write-ahead dedup reservation BEFORE physical OS notification post.
        // Filter alerts by currently enabled notification preferences AND
        // opt-out epoch before reserving so disabled alerts are not suppressed
        // forever if the user later enables them (wait: if user opts in later,
        // re-enabling seeds silently anyway, and we fail closed on opt-out).
        if (optOutEpoch != _optOutEpoch) {
          committedState = nextState;
          return true;
        }

        final eligible = _filterEligibleAlerts(pendingAlerts);
        if (eligible.isNotEmpty) {
          final reserved = await _store.reserveDispatchedEvents(
            eligible.map((e) => e.eventId).toList(growable: false),
          );
          if (reserved == null) {
            // Fail closed on persist error: do NOT post duplicate OS alerts.
            committedState = nextState;
            return true;
          }
          final reservedSet = reserved.toSet();
          final toPost = eligible
              .where((e) => reservedSet.contains(e.eventId))
              .toList(growable: false);
          if (toPost.isNotEmpty &&
              optOutEpoch == _optOutEpoch &&
              !_disposed &&
              scope.isStillActiveFor(
                (_currentConnectionLookup == null
                    ? connection
                    : _currentConnectionLookup!()),
              )) {
            await _postAlerts(
              connection: connection,
              scope: scope,
              events: toPost,
              optOutEpoch: optOutEpoch,
            );
          }
        }
        committedState = nextState;
        return true;
      });

      if (persistedOk &&
          committedState != null &&
          bindingEpoch == _bindingEpoch) {
        _state = committedState;
      }
    } finally {
      _checking = false;
      if (!_disposed) notifyListeners();
    }
  }

  List<FreeModelAlertEvent> _filterEligibleAlerts(
    List<FreeModelAlertEvent> events,
  ) {
    final prefs = notificationPrefs.value;
    if (!prefs.enabled || isParkedAutomotive) return const [];
    return [
      for (final event in events)
        if (event.type == FreeModelAlertType.newFree &&
            prefs.kindEnabled(HermesNotificationKind.newFreeModels))
          event
        else if ((event.type == FreeModelAlertType.assignedRemoved ||
                event.type == FreeModelAlertType.assignedBecamePaid) &&
            prefs.kindEnabled(
              HermesNotificationKind.assignedFreeModelUnavailable,
            ))
          event,
    ];
  }

  Future<void> _postAlerts({
    required SavedConnection connection,
    required MonitorScopeIdentity scope,
    required List<FreeModelAlertEvent> events,
    required int optOutEpoch,
  }) async {
    final strings = _currentNotificationStrings();

    // Group new-free events per provider to prevent spam bursts.
    final newByProvider = <String, List<FreeModelAlertEvent>>{};
    final unavailable = <FreeModelAlertEvent>[];
    for (final e in events) {
      if (e.type == FreeModelAlertType.newFree) {
        newByProvider.putIfAbsent(e.canonicalProvider, () => []).add(e);
      } else {
        unavailable.add(e);
      }
    }

    for (final entry in newByProvider.entries) {
      if (_disposed ||
          optOutEpoch != _optOutEpoch ||
          !notificationKindEnabled(HermesNotificationKind.newFreeModels) ||
          !scope.isStillActiveFor(
            (_currentConnectionLookup == null
                ? connection
                : _currentConnectionLookup!()),
          )) {
        return;
      }
      final providerLabel =
          FreeModelsAdapterRegistry.adapterFor(entry.key)?.displayName ??
          entry.key;
      final list = entry.value;
      final single = list.length == 1;
      final title = single
          ? strings.ng_free_models_single_new_title(providerLabel)
          : strings.ng_free_models_batch_new_title(
              '${list.length}',
              providerLabel,
            );
      final previewNames = list
          .take(3)
          .map((e) => e.entry.displayName ?? e.modelId)
          .join(', ');
      final body = list.length > 3
          ? '$previewNames +${list.length - 3}'
          : previewNames;
      final batchEventId = 'batch:${list.map((e) => e.eventId).join('|')}';

      await _showAndTrack(
        kind: HermesNotificationKind.newFreeModels,
        connection: connection,
        title: title,
        body: body,
        eventId: batchEventId,
        provider: entry.key,
        modelId: single ? list.first.modelId : null,
        filter: 'new',
      );
    }

    for (final event in unavailable) {
      if (_disposed ||
          optOutEpoch != _optOutEpoch ||
          !notificationKindEnabled(
            HermesNotificationKind.assignedFreeModelUnavailable,
          ) ||
          !scope.isStillActiveFor(
            (_currentConnectionLookup == null
                ? connection
                : _currentConnectionLookup!()),
          )) {
        return;
      }
      final providerLabel =
          FreeModelsAdapterRegistry.adapterFor(
            event.canonicalProvider,
          )?.displayName ??
          event.canonicalProvider;
      final title = event.type == FreeModelAlertType.assignedBecamePaid
          ? strings.ng_free_models_paid_alert_title
          : strings.ng_free_models_removed_alert_title;
      final targets = event.assignments
          .map((a) => a.targetLabel)
          .toSet()
          .take(4)
          .join(', ');
      final body = strings.ng_free_models_alert_affected(
        event.modelId,
        providerLabel,
        targets,
      );
      await _showAndTrack(
        kind: HermesNotificationKind.assignedFreeModelUnavailable,
        connection: connection,
        title: title,
        body: body,
        eventId: event.eventId,
        provider: event.canonicalProvider,
        modelId: event.modelId,
        filter: event.type == FreeModelAlertType.assignedBecamePaid
            ? 'paid'
            : 'removed',
      );
    }
  }

  Future<void> _showAndTrack({
    required HermesNotificationKind kind,
    required SavedConnection connection,
    required String title,
    required String body,
    required String eventId,
    required String provider,
    String? modelId,
    required String filter,
  }) async {
    final scope = _scope;
    final epoch = _optOutEpoch;
    final binding = _bindingEpoch;
    final enrolmentRevision = notificationPrefs.value.freeModelsRevision;
    bool current() =>
        !_disposed &&
        epoch == _optOutEpoch &&
        binding == _bindingEpoch &&
        notificationKindEnabled(kind) &&
        scope != null &&
        scope.isStillActiveFor(
          _currentConnectionLookup == null
              ? connection
              : _currentConnectionLookup!(),
        );
    Future<bool> canPost() async {
      if (!current()) return false;
      await _notifications.refreshAuthorization();
      await NotificationPrefsStore.settlePendingWrites();
      await _prefs.reload();
      final raw = _prefs.getString(NotificationPrefsStore.storageKey);
      if (raw == null || !_notifications.permissionGranted) return false;
      final persisted = NotificationPrefs.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (!persisted.kindEnabled(kind) || !current()) return false;
      // Rehydrate credentials from their existing approved store. A cached
      // SavedConnection alone is not proof after another engine edits it.
      if (_currentConnectionLookup != null) {
        final manager = await ConnectionManager.create(_prefs);
        final fresh = manager
            .getConnections()
            .where((c) => c.id == connection.id)
            .firstOrNull;
        if (!scope!.isStillActiveFor(fresh)) return false;
      }
      await _prefs.reload();
      final latestRaw = _prefs.getString(NotificationPrefsStore.storageKey);
      if (latestRaw == null || _store.readActiveScopeKey() != scope?.scopeKey) {
        return false;
      }
      final latest = NotificationPrefs.fromJson(
        jsonDecode(latestRaw) as Map<String, dynamic>,
      );
      return latest.freeModelsRevision == enrolmentRevision &&
          latest.kindEnabled(kind) &&
          current();
    }

    final effectiveProfile = connection.gatewayProfile?.trim();
    final scoped =
        connection.id +
        ((effectiveProfile != null && effectiveProfile.isNotEmpty)
            ? '::profile:${Uri.encodeComponent(effectiveProfile)}'
            : '');
    final identity = jsonEncode([kind.name, scoped, '', eventId]);
    final notifId = TurnNotificationService.notificationIdFor(identity);
    if (!await _recordPostedNotificationId(notifId)) return;

    final posted = await _notifications.showKind(
      kind: kind,
      origin: connection,
      canPost: canPost,
      windowsStillNeeded: current,
      windowsTarget: WindowsToastTarget.captureFreeModels(
        connection,
        provider: provider,
        modelId: modelId,
        filter: filter,
      ),
      title: title,
      body: body,
      eventId: eventId,
      connectionId: connection.id,
      profile: connection.gatewayProfile,
      payload: jsonEncode({
        'route': 'free_models',
        'freeModelsProvider': provider,
        'freeModelsFilter': filter,
        'freeModelsModelId': ?modelId,
      }),
    );
    if (!posted || !notificationKindEnabled(kind)) {
      await _notifications.cancelNotificationById(notifId);
    }
  }

  Future<bool> _recordPostedNotificationId(int id) async {
    try {
      final list = _prefs.getStringList(_postedIdsKey)?.toList() ?? <String>[];
      final str = '$id';
      if (!list.contains(str)) {
        list.add(str);
        if (list.length > 64) {
          list.removeRange(0, list.length - 64);
        }
        return await _prefs.setStringList(_postedIdsKey, list);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _scheduleOperation(Future<void> Function() action) {
    final previous = _scheduleTail;
    final run = previous == null
        ? action()
        : previous.then(
            (_) => action(),
            onError: (Object _, StackTrace _) => action(),
          );
    _scheduleTail = run;
    return run.whenComplete(() {
      if (identical(_scheduleTail, run)) _scheduleTail = null;
    });
  }

  Future<void> _cancelAlertsForOptOut() => _scheduleOperation(() async {
    _desktopTimer?.cancel();
    _desktopTimer = null;
    await _onCancelNative();
    try {
      final list = _prefs.getStringList(_postedIdsKey) ?? const [];
      for (final raw in list) {
        final id = int.tryParse(raw);
        if (id != null) {
          await _notifications.cancelNotificationById(id);
        }
      }
      await _prefs.remove(_postedIdsKey);
    } catch (_) {
      // Retain the existing fail-closed dispatch fences; scheduling still has
      // to converge even when a notification cancellation is unavailable.
    } finally {
      await _reconcileBackgroundSchedule();
    }
  });

  Future<void> _syncBackgroundSchedule() =>
      _scheduleOperation(_reconcileBackgroundSchedule);

  /// Cancellation and scheduling share ownership, including their late
  /// callbacks. Read aggregate policy again after every platform await: one
  /// disabled kind must not strand the other, nor can an old completion revive
  /// a job/timer after both kinds (or the master) were switched off.
  Future<void> _reconcileBackgroundSchedule() async {
    while (true) {
      final revision = notificationPrefs.value.freeModelsRevision;
      final wanted =
          !isParkedAutomotive && anyAlertKindEnabled && _consentAccepted;
      if (!wanted) {
        _desktopTimer?.cancel();
        _desktopTimer = null;
        await _onCancelNative();
      } else {
        final native = FreeModelsBackgroundBridge.supportsNativeScheduler;
        final scheduled =
            native && await FreeModelsBackgroundBridge.isScheduled();
        if (revision != notificationPrefs.value.freeModelsRevision) continue;
        if (!scheduled) await _onScheduleNative(_periodicInterval.inMinutes);
      }
      if (revision != notificationPrefs.value.freeModelsRevision) continue;
      if (wanted &&
          !_disposed &&
          _enableLifecycleTimers &&
          !FreeModelsBackgroundBridge.supportsNativeScheduler) {
        _desktopTimer ??= Timer.periodic(_periodicInterval, (_) {
          unawaited(runCheck(manual: false));
        });
      }
      return;
    }
  }

  void _onPrefsChanged() {
    if (_disposed) return;
    if (!anyAlertKindEnabled) {
      _optOutEpoch++;
      if (_lastAlertsEnabled) {
        _bindingEpoch++;
        _activeCheck = null;
        final scope = _scope;
        if (scope != null) {
          unawaited(_withCommitLease(() => _store.clearState(scope.scopeKey)));
        }
      }
      unawaited(_cancelAlertsForOptOut());
    } else {
      unawaited(_syncBackgroundSchedule());
    }
    _lastAlertsEnabled = anyAlertKindEnabled;
    notifyListeners();
  }

  void _onBarrierChanged() {
    if (_disposed) return;
    final scope = _scope;
    if (scope != null && !scope.isBarrierCurrent) {
      _bindingEpoch++;
      _activeCheck = null;
    }
  }

  Future<CatalogAdapterFetchResult> _fetchCatalog(
    FreeModelsCatalogAdapter adapter,
  ) {
    final custom = _customCatalogFetcher;
    if (custom != null) return custom(adapter);
    return adapter.fetchCatalog(httpClient: _publicHttpClient);
  }

  Future<FreeModelsInventorySnapshot> _collectInventory(
    SavedConnection connection,
  ) {
    final custom = _customInventoryCollector;
    if (custom != null) return custom(connection, _prefs);
    final scope = _scope;
    final binding = _bindingEpoch;
    final enrolment = _optOutEpoch;
    return FreeModelsAssignmentInventory.collect(
      connection: connection,
      prefs: _prefs,
      dashboardClient: _dashboardClient,
      apiClient: _apiClient,
      readBots: _botReader,
      isCurrent: () =>
          !_disposed &&
          binding == _bindingEpoch &&
          enrolment == _optOutEpoch &&
          scope != null &&
          scope.isStillActiveFor(
            _currentConnectionLookup == null
                ? connection
                : _currentConnectionLookup!(),
          ),
    );
  }

  static AppLocalizations _currentNotificationStrings() =>
      lookupAppLocalizations(
        resolvePreferredLocale(
          PlatformDispatcher.instance.locales,
          AppLocalizations.supportedLocales,
        ),
      );

  /// Executes one bounded headless background check without mounting any UI,
  /// grabbing focus, or touching chat transcripts/history.
  static Future<bool> runHeadlessBackgroundCheck({
    SharedPreferences? prefs,
    ConnectionManager? connManager,
    TurnNotificationService? notifications,
    FreeModelsCatalogFetcher? catalogFetcher,
    FreeModelsInventoryCollector? inventoryCollector,
    Duration budget = const Duration(seconds: 35),
  }) async {
    if (isParkedAutomotive) return false;
    final storePrefs = prefs ?? await SharedPreferences.getInstance();
    await storePrefs.reload();
    await NotificationPrefsStore.load();
    final nPrefs = notificationPrefs.value;
    final alertsOn =
        nPrefs.enabled &&
        (nPrefs.kindEnabled(HermesNotificationKind.newFreeModels) ||
            nPrefs.kindEnabled(
              HermesNotificationKind.assignedFreeModelUnavailable,
            ));
    if (!alertsOn) {
      await FreeModelsBackgroundBridge.cancelPeriodic();
      return false;
    }
    final store = FreeModelsStore(storePrefs);
    if (!store.readCatalogConsent()) {
      return false;
    }

    await AndroidUserCaStore.load();
    final manager = connManager ?? await ConnectionManager.create(storePrefs);
    final connections = manager.getConnections();
    if (connections.isEmpty) return false;

    final selectedId =
        GatewayFleet.primaryId(manager, connections) ??
        NextGenPreferences.currentConnectionId(storePrefs) ??
        connections.first.id;
    final activeKey = store.readActiveScopeKey();
    final enrolledConnection = activeKey == null
        ? null
        : connections
              .where(
                (c) =>
                    MonitorScopeIdentity.fromConnection(c).scopeKey ==
                    activeKey,
              )
              .firstOrNull;
    // Never replace a deleted/edited enrolled account with an unrelated saved
    // gateway merely because it became the first/primary connection.
    if (activeKey != null && enrolledConnection == null) return false;
    final connection =
        enrolledConnection ??
        connections.where((c) => c.id == selectedId).firstOrNull ??
        connections.first;

    final service = FreeModelsMonitorService(
      prefs: storePrefs,
      notifications: notifications ?? TurnNotificationService.shared,
      catalogFetcher: catalogFetcher,
      inventoryCollector: inventoryCollector,
      enableLifecycleTimers: false,
    );
    try {
      service.bind(
        connection: connection,
        recordActiveScope: false,
        currentConnectionLookup: () => manager
            .getConnections()
            .where((c) => c.id == connection.id)
            .firstOrNull,
      );
      await service.runCheck(manual: false).timeout(budget);
      return true;
    } catch (_) {
      return false;
    } finally {
      service.dispose();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _optOutEpoch++;
    _bindingEpoch++;
    _desktopTimer?.cancel();
    _desktopTimer = null;
    notificationPrefs.removeListener(_onPrefsChanged);
    ConnectionMutationBarrier.removeListener(_onBarrierChanged);
    super.dispose();
  }
}

/// Native Android `JobScheduler` and iOS `BGAppRefreshTask` headless Dart
/// entrypoint. Runs catalog + inventory checks without UI or chat history.
@pragma('vm:entry-point')
Future<void> freeModelsBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kDebugMode) debugPrint('FreeModels headless Dart entrypoint');
  var ok = false;
  try {
    ok = await FreeModelsMonitorService.runHeadlessBackgroundCheck();
  } catch (_) {
    ok = false;
  } finally {
    await FreeModelsBackgroundBridge.completeJob(success: ok);
  }
}
