part of 'discover_controller.dart';

typedef _OperationScopeKey = ({String owner, Object gateway, Object? epoch});

class _OperationLease {
  _OperationLease(this.scope, this.keyId, this.controller);
  final _OperationScopeKey scope;
  final String keyId;
  final Object controller;
  bool get current =>
      _DiscoverOperations.current(scope) &&
      identical(_DiscoverOperations.entries[scope]?.leases[keyId], this);
}

class _OwnerOperations {
  final states = <String, DiscoverOperation>{};
  final preparers = <String, Object>{};
  final leases = <String, _OperationLease>{};
}

/// Scoped display receipts + physical-operation leases, not a gateway/client
/// cache. Gateway references are replaced by Expando tokens. Terminal history
/// is bounded; active leases survive view exit until their existing RPC settles.
abstract final class _DiscoverOperations {
  static final _tokens = Expando<Object>();
  static final entries = <_OperationScopeKey, _OwnerOperations>{};
  static final _selected = <Object, _OperationScopeKey>{};
  static final changed = ValueNotifier<int>(0);
  static bool _queued = false;
  static bool _watching = false;

  static _OperationScopeKey key(DiscoverOwnerSnapshot owner, Object fallback) {
    final candidate = owner.gatewayIdentity;
    final identity =
        candidate == null ||
            candidate is String ||
            candidate is num ||
            candidate is bool
        ? fallback
        : candidate;
    return (
      owner: owner.durableOwnerKey,
      gateway: _tokens[identity] ??= Object(),
      epoch: owner.barrierEpoch,
    );
  }

  static bool current(_OperationScopeKey key) =>
      !_selected.containsKey(key.gateway) || _selected[key.gateway] == key;
  static void signal() {
    if (_queued) return;
    _queued = true;
    Zone.root.scheduleMicrotask(() {
      _queued = false;
      changed.value++;
    });
  }

  static void activate(_OperationScopeKey key) {
    if (!_watching) {
      _watching = true;
      HermesSignInVault.instance.addListener(() {
        entries.clear();
        _selected.clear();
        signal();
      });
    }
    final previous = _selected[key.gateway];
    _selected[key.gateway] =
        key; // Revoke old authority before any notification.
    if (previous != null && previous != key) abort(previous);
    final bucket = entries.remove(key) ?? _OwnerOperations();
    entries[key] = bucket;
    trim();
  }

  static void trim() {
    while (entries.length > 4) {
      final evictable = entries.keys
          .where((key) => entries[key]!.leases.isEmpty)
          .firstOrNull;
      if (evictable == null) break;
      entries.remove(evictable);
      if (_selected[evictable.gateway] == evictable) {
        _selected.remove(evictable.gateway);
      }
    }
    for (final bucket in entries.values) {
      while (bucket.states.length > 32) {
        final removable = bucket.states.entries
            .where((entry) => !entry.value.blocksMutation)
            .firstOrNull;
        if (removable == null) break;
        bucket.states.remove(removable.key);
      }
    }
  }

  static void abort(_OperationScopeKey key, [Object? controller]) {
    final bucket = entries[key];
    if (bucket == null) return;
    for (final lease in bucket.leases.values.toList()) {
      if (controller != null && !identical(controller, lease.controller)) {
        continue;
      }
      final state = bucket.states[lease.keyId];
      if (state != null) {
        bucket.states[lease.keyId] = state.copyWith(
          stage: DiscoverOperationStage.outcomeUnknown,
        );
      }
      bucket.leases.remove(lease.keyId);
    }
    for (final id in bucket.preparers.keys.toList()) {
      if (controller != null && !identical(controller, bucket.preparers[id])) {
        continue;
      }
      if (bucket.states[id]?.stage == DiscoverOperationStage.preparing) {
        bucket.states.remove(id);
      }
      bucket.preparers.remove(id);
    }
    signal();
  }

  static bool prepare(
    _OperationScopeKey key,
    Object controller,
    DiscoverOperation operation,
  ) {
    if (!current(key)) return false;
    final bucket = entries.putIfAbsent(key, _OwnerOperations.new);
    if (bucket.states[operation.keyId]?.blocksMutation ?? false) return false;
    bucket.states[operation.keyId] = operation;
    bucket.preparers[operation.keyId] = controller;
    signal();
    return true;
  }

  static void endPreparation(
    _OperationScopeKey key,
    Object controller,
    String id,
  ) {
    final bucket = entries[key];
    if (bucket == null || !identical(bucket.preparers[id], controller)) return;
    bucket.preparers.remove(id);
    if (bucket.states[id]?.stage == DiscoverOperationStage.preparing) {
      bucket.states.remove(id);
    }
    signal();
  }

  static _OperationLease? claim(
    _OperationScopeKey key,
    Object controller,
    DiscoverOperation operation,
  ) {
    if (!current(key)) return null;
    final bucket = entries.putIfAbsent(key, _OwnerOperations.new);
    final existing = bucket.states[operation.keyId];
    final ownPreparation =
        existing?.stage == DiscoverOperationStage.preparing &&
        identical(bucket.preparers[operation.keyId], controller);
    if (bucket.leases.containsKey(operation.keyId) ||
        ((existing?.blocksMutation ?? false) && !ownPreparation)) {
      return null;
    }
    final lease = _OperationLease(key, operation.keyId, controller);
    bucket.leases[operation.keyId] = lease;
    bucket.states[operation.keyId] = operation;
    signal();
    return lease;
  }

  static bool publish(_OperationLease lease, DiscoverOperation state) {
    if (!lease.current) return false;
    entries[lease.scope]!.states[state.keyId] = state;
    signal();
    return true;
  }

  static void restore(_OperationScopeKey key, DiscoverOperation state) {
    if (!current(key)) return;
    entries
        .putIfAbsent(key, _OwnerOperations.new)
        .states
        .putIfAbsent(
          state.keyId,
          () => state.busy
              ? state.copyWith(stage: DiscoverOperationStage.outcomeUnknown)
              : state,
        );
    trim();
    signal();
  }

  static void finish(_OperationLease lease) {
    final bucket = entries[lease.scope];
    if (identical(bucket?.leases[lease.keyId], lease)) {
      bucket!.leases.remove(lease.keyId);
    }
    trim();
    signal();
  }
}

extension DiscoverControllerOperations on DiscoverController {
  void _bindOperations() {
    _operationScopeKey = _DiscoverOperations.key(_owner, _admin);
    _DiscoverOperations.activate(_operationScopeKey!);
  }

  String catalogueVersionFor(DiscoverPluginItem item) =>
      _pluginCatalogEntries
          .where((entry) => entry.name == item.name)
          .firstOrNull
          ?.version ??
      item.version;

  DiscoverOperation? operationFor(String keyId) =>
      _operationScopeKey == null ||
          !_DiscoverOperations.current(_operationScopeKey!)
      ? null
      : _DiscoverOperations.entries[_operationScopeKey]?.states[keyId];

  bool _operationBlocksMutation(String keyId) {
    final state = operationFor(keyId);
    if (state?.stage == DiscoverOperationStage.preparing &&
        identical(
          _DiscoverOperations.entries[_operationScopeKey]?.preparers[keyId],
          _operationToken,
        )) {
      return false;
    }
    return state?.blocksMutation ?? false;
  }

  DiscoverOperation? get latestOperation {
    if (_operationScopeKey == null ||
        !_DiscoverOperations.current(_operationScopeKey!)) {
      return null;
    }
    DiscoverOperation? newest;
    for (final state
        in _DiscoverOperations.entries[_operationScopeKey]?.states.values ??
            const <DiscoverOperation>[]) {
      if (newest == null ||
          (state.busy && !newest.busy) ||
          (state.busy == newest.busy &&
              state.updatedAtMs >= newest.updatedAtMs)) {
        newest = state;
      }
    }
    return newest;
  }

  /// UI teardown releases its subscription, not an already dispatched write.
  /// Explicit dispose still synchronously revokes all callbacks (unit/race API).
  void releaseView() {
    onOwnerInvalidated = null;
    _viewReleased = true;
    if (_operationFlights == 0) dispose();
  }

  void _onOperationChanged() {
    if (_disposed) return;
    if (!identical(Zone.current, _callbackZone)) {
      _callbackZone.run(_onOperationChanged);
      return;
    }
    if (_disposed ||
        _operationScopeKey == null ||
        !_DiscoverOperations.current(_operationScopeKey!)) {
      return;
    }
    final states =
        _DiscoverOperations.entries[_operationScopeKey]?.states ??
        const <String, DiscoverOperation>{};
    var dirty = states.length != _observedOperations.length;
    _observedOperations.removeWhere((key, _) => !states.containsKey(key));
    var needsRead = false;
    for (final state in states.values) {
      final previous = _observedOperations[state.keyId];
      if (!identical(previous, state)) {
        dirty = true;
        _observedOperations[state.keyId] = state;
        if (_operationFlights == 0 &&
            const {
              DiscoverOperationStage.ready,
              DiscoverOperationStage.needsSetup,
              DiscoverOperationStage.restartRequired,
            }.contains(state.stage)) {
          needsRead = true;
        }
      }
    }
    if (!dirty) return;
    _safeNotify();
    if (needsRead && !_operationRefreshRunning) {
      unawaited(checkOperationState());
    }
  }

  Future<void> checkOperationState() async {
    if (_operationRefreshRunning ||
        !isEpochCurrent(_epoch, _owner) ||
        _operationScopeKey == null ||
        !_DiscoverOperations.current(_operationScopeKey!)) {
      return;
    }
    _operationRefreshRunning = true;
    final refreshToken = Object();
    _operationRefreshToken = refreshToken;
    final epoch = _epoch;
    final owner = _owner;
    try {
      await Future.wait([loadPluginsInventory(), loadSkillsInventory()]);
      await _pollActiveSpawnedSkills();
      if (!isEpochCurrent(epoch, owner)) return;
      for (final state
          in (_DiscoverOperations.entries[_operationScopeKey]?.states.values
                  .toList() ??
              <DiscoverOperation>[])) {
        if (state.stage != DiscoverOperationStage.outcomeUnknown) continue;
        // Presence alone cannot prove an old UPDATE committed. Require its
        // exact requested catalogue SHA before discharging an uncertain update.
        if (state.keyId.startsWith('plugin:')) {
          final record = _installedPlugins
              .where(
                (item) =>
                    item.name == state.keyId.substring(7) ||
                    item.catalogName == state.keyId.substring(7),
              )
              .firstOrNull;
          if (record == null ||
              state.ref.isEmpty ||
              record.installedSha != state.ref) {
            continue;
          }
        } else if (!_installedSkills.any(
          (item) => item.name == state.keyId.substring(6),
        )) {
          continue;
        }
        final reconciled = _operationInventoryResult(state);
        await _saveOperation(reconciled);
        if (!isEpochCurrent(epoch, owner)) return;
        _DiscoverOperations.entries[_operationScopeKey]!.states[state.keyId] =
            reconciled;
        _DiscoverOperations.signal();
      }
    } catch (error) {
      if (isEpochCurrent(epoch, owner) &&
          _DiscoverOperations.current(_operationScopeKey!)) {
        final bucket = _DiscoverOperations.entries[_operationScopeKey];
        for (final state
            in bucket?.states.values.toList() ?? const <DiscoverOperation>[]) {
          if (state.stage == DiscoverOperationStage.outcomeUnknown) {
            bucket!.states[state.keyId] = state.copyWith(
              error: _safeOperationError(error),
            );
          }
        }
        _DiscoverOperations.signal();
      }
    } finally {
      if (identical(_operationRefreshToken, refreshToken)) {
        _operationRefreshRunning = false;
        _operationRefreshToken = null;
      }
    }
  }

  Future<void> prepareOperation({
    required String keyId,
    required String name,
    required String verb,
    String source = '',
    String version = '',
    String ref = '',
    required Future<void> Function() action,
  }) async {
    final epoch = _epoch;
    final owner = _owner;
    if (!isEpochCurrent(epoch, owner)) return;
    final state = DiscoverOperation(
      keyId: keyId,
      itemName: name,
      verb: verb,
      source: _operationSource(source),
      version: version,
      ref: ref,
      stage: DiscoverOperationStage.preparing,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final key = _operationScopeKey!;
    if (!_DiscoverOperations.prepare(key, _operationToken, state)) return;
    _safeNotify();
    try {
      await action();
    } finally {
      _DiscoverOperations.endPreparation(key, _operationToken, keyId);
      if (isEpochCurrent(epoch, owner)) _safeNotify();
    }
  }

  void failPreparation(String keyId, String message) {
    final key = _operationScopeKey;
    final bucket = _DiscoverOperations.entries[key];
    if (key == null ||
        !_DiscoverOperations.current(key) ||
        !identical(bucket?.preparers[keyId], _operationToken)) {
      return;
    }
    final state = bucket?.states[keyId];
    if (state?.stage == DiscoverOperationStage.preparing) {
      bucket!.states[keyId] = state!.copyWith(
        stage: DiscoverOperationStage.failed,
        error: redactLogText(message),
      );
      _DiscoverOperations.signal();
    }
  }

  String _operationSource(String source) {
    final safe = redactLogText(source);
    final uri = Uri.tryParse(safe);
    return uri != null && uri.hasAuthority
        ? uri.replace(userInfo: '', query: '').toString()
        : safe;
  }

  String _safeOperationError(Object error) {
    final value = redactLogText(DiscoverController._errorText(error));
    return value.length > 400 ? value.substring(0, 400) : value;
  }

  Future<void> _saveOperation(DiscoverOperation state) async {
    final status = switch (state.stage) {
      DiscoverOperationStage.outcomeUnknown =>
        DiscoverInstallStatus.outcomeUnknown,
      DiscoverOperationStage.ready => DiscoverInstallStatus.completed,
      DiscoverOperationStage.needsSetup => DiscoverInstallStatus.needsSetup,
      DiscoverOperationStage.restartRequired =>
        DiscoverInstallStatus.restartRequired,
      DiscoverOperationStage.failed ||
      DiscoverOperationStage.awaitingConfirmation =>
        DiscoverInstallStatus.failed,
      _ => DiscoverInstallStatus.pendingDispatch,
    };
    final record = DiscoverInstallRecord(
      keyId: 'operation:${state.keyId}',
      kind: 'operation',
      itemName: state.itemName,
      identifier: state.source,
      status: status,
      operation: state,
      updatedAtMs: state.updatedAtMs,
    );
    final epoch = _epoch;
    final owner = _owner;
    if (owner.authFingerprint.isNotEmpty && owner.baseUrl.isNotEmpty) {
      await _installRegistry.put(owner.durableOwnerKey, record);
    }
    // Anonymous legacy/test bindings have no credential namespace. Never put
    // their display receipts in a durable bucket shared with another account.
    if (isEpochCurrent(epoch, owner)) _installRecords[record.keyId] = record;
  }

  void _syncInstallFeedback(DiscoverInstallRecord record) {
    final state = operationFor(record.keyId);
    if (state == null || _disposed) return;
    final stage = switch (record.status) {
      DiscoverInstallStatus.failed => DiscoverOperationStage.failed,
      DiscoverInstallStatus.outcomeUnknown =>
        DiscoverOperationStage.outcomeUnknown,
      DiscoverInstallStatus.spawned => DiscoverOperationStage.installing,
      _ => state.stage,
    };
    final next = state.copyWith(
      stage: stage,
      error: record.errorMessage == null
          ? null
          : redactLogText(record.errorMessage!),
    );
    _DiscoverOperations.entries[_operationScopeKey]?.states[record.keyId] =
        next;
    _DiscoverOperations.signal();
    unawaited(_saveOperation(next).catchError((Object _) {}));
  }

  void _syncClearedInstallFeedback(String keyId) {
    if (_DiscoverOperations.entries[_operationScopeKey]?.leases.containsKey(
          keyId,
        ) ??
        false) {
      return;
    }
    final state = operationFor(keyId);
    if (state == null || _disposed) return;
    if (state.stage == DiscoverOperationStage.outcomeUnknown &&
        keyId.startsWith('plugin:') &&
        state.ref.isNotEmpty) {
      final record = _installedPlugins
          .where(
            (item) =>
                item.name == keyId.substring(7) ||
                item.catalogName == keyId.substring(7),
          )
          .firstOrNull;
      if (record?.installedSha != state.ref) return;
    }
    final next = _operationInventoryResult(state);
    if (next.stage == DiscoverOperationStage.outcomeUnknown) return;
    _DiscoverOperations.entries[_operationScopeKey]?.states[keyId] = next;
    _DiscoverOperations.signal();
    unawaited(_saveOperation(next).catchError((Object _) {}));
  }

  void _operationVerifying(String keyId) {
    final key = _operationScopeKey;
    final bucket = _DiscoverOperations.entries[key];
    final lease = bucket?.leases[keyId];
    final state = bucket?.states[keyId];
    if (lease != null &&
        state != null &&
        identical(lease.controller, _operationToken)) {
      _DiscoverOperations.publish(
        lease,
        state.copyWith(stage: DiscoverOperationStage.verifying),
      );
    }
  }

  DiscoverOperation _operationInventoryResult(
    DiscoverOperation state, {
    bool restart = false,
    List<String> env = const [],
    List<String> dependencies = const [],
    String? error,
  }) {
    var enabled = false;
    var verified = false;
    var installedVersion = '';
    var installedRef = '';
    if (state.keyId.startsWith('plugin:')) {
      final name = state.keyId.substring(7);
      final record = _installedPlugins
          .where((item) => item.name == name || item.catalogName == name)
          .firstOrNull;
      verified =
          record != null && _pluginsInstalledStatus == DiscoverLoadStatus.ready;
      if (verified) {
        installedVersion = record.version;
        installedRef = record.installedSha ?? '';
        if (state.verb == 'install' &&
            state.ref.isNotEmpty &&
            installedRef.isNotEmpty &&
            installedRef != state.ref) {
          verified = false;
        }
      }
      enabled = record?.enabled ?? false;
      env = {
        ...env,
        if (record?.hasSettingsSchema != true) ...state.missingEnv,
        ...?record?.missingRequiredSettings,
      }.toList();
      dependencies = {...state.missingDependencies, ...dependencies}.toList();
      if (record?.servers.any((server) => server.state != 'connected') ??
          false) {
        dependencies = {
          ...dependencies,
          ...record!.servers
              .where((server) => server.state != 'connected')
              .map((server) => server.name),
        }.toList();
      }
    } else {
      final record = _installedSkills
          .where((item) => item.name == state.keyId.substring(6))
          .firstOrNull;
      verified =
          record != null && _skillsInstalledStatus == DiscoverLoadStatus.ready;
      enabled = record?.enabled ?? false;
    }
    final stage = error != null
        ? DiscoverOperationStage.failed
        : !verified
        ? DiscoverOperationStage.outcomeUnknown
        : env.isNotEmpty || dependencies.isNotEmpty
        ? DiscoverOperationStage.needsSetup
        : restart
        ? DiscoverOperationStage.restartRequired
        : !enabled
        ? DiscoverOperationStage.needsSetup
        : DiscoverOperationStage.ready;
    return state.copyWith(
      stage: stage,
      enabled: enabled,
      installedVersion: installedVersion,
      installedRef: installedRef,
      missingEnv: env,
      missingDependencies: dependencies,
      clearError: error == null,
      error: error,
    );
  }

  DiscoverOperation _operationResult(DiscoverOperation state, Object? result) {
    if (result is PluginInstallOutcome) {
      if (!result.ok) {
        return state.copyWith(
          stage: result.consentRequired
              ? DiscoverOperationStage.awaitingConfirmation
              : DiscoverOperationStage.failed,
          error: result.message == null
              ? ngL.rel_ops_cap_the_plugin_was_not_changed
              : redactLogText(result.message!),
        );
      }
      return _operationInventoryResult(
        state,
        restart: result.restartRequired,
        env: result.missingEnv,
        dependencies: result.missingDependencies,
        error: result.loadError?.trim().isNotEmpty == true
            ? redactLogText(result.loadError!)
            : null,
      );
    }
    if (result is PluginMutation) {
      if (!result.ok) {
        return state.copyWith(
          stage: result.consentRequired
              ? DiscoverOperationStage.awaitingConfirmation
              : DiscoverOperationStage.failed,
          error: result.message == null
              ? ngL.rel_ops_cap_the_plugin_was_not_changed
              : redactLogText(result.message!),
        );
      }
      return _operationInventoryResult(
        state,
        restart:
            result.restartRequired ||
            (!result.unchanged && !result.gatewayReloaded),
        dependencies: result.missingDependencies,
        error: result.loadError?.trim().isNotEmpty != true
            ? null
            : redactLogText(result.loadError!),
      );
    }
    if (result is HubInstallResult) {
      final record = _installRecords[state.keyId];
      if (record?.status == DiscoverInstallStatus.spawned) {
        return state.copyWith(stage: DiscoverOperationStage.installing);
      }
      if (record?.status == DiscoverInstallStatus.outcomeUnknown) {
        return state.copyWith(stage: DiscoverOperationStage.outcomeUnknown);
      }
      if (result.scan.blocked ||
          result.scan.caution ||
          record?.status == DiscoverInstallStatus.failed) {
        return state.copyWith(
          stage: DiscoverOperationStage.failed,
          error: redactLogText(record?.errorMessage ?? result.scan.verdict),
        );
      }
      return _operationInventoryResult(state);
    }
    return state.copyWith(
      stage: DiscoverOperationStage.failed,
      error: ngL.ng_discover_operation_not_started,
    );
  }

  Future<T?> _runOperation<T extends Object>({
    required String keyId,
    required String name,
    required String verb,
    String source = '',
    String version = '',
    String ref = '',
    required Future<T?> Function() action,
  }) async {
    final epoch = _epoch;
    final owner = _owner;
    if (!isEpochCurrent(epoch, owner)) return null;
    final prepared = operationFor(keyId);
    var state = DiscoverOperation(
      keyId: keyId,
      itemName: prepared?.itemName ?? name,
      verb: verb,
      source: prepared?.source.isNotEmpty == true
          ? prepared!.source
          : _operationSource(source),
      version: prepared?.version.isNotEmpty == true
          ? prepared!.version
          : version,
      ref: ref.isNotEmpty ? ref : prepared?.ref ?? '',
      stage: verb == 'update'
          ? DiscoverOperationStage.updating
          : DiscoverOperationStage.installing,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final lease = _DiscoverOperations.claim(
      _operationScopeKey!,
      _operationToken,
      state,
    );
    if (lease == null) return null;
    _operationFlights++;
    _safeNotify();
    bool current() => lease.current && isEpochCurrent(epoch, owner);
    try {
      await _ensureRegistryLoaded(throwOnError: true);
      if (!current()) return null;
      final previous = _installRecords['operation:$keyId'];
      if (previous?.blocksNewInstall ?? false) {
        state = (previous!.operation ?? state).copyWith(
          stage: DiscoverOperationStage.outcomeUnknown,
        );
        _DiscoverOperations.publish(lease, state);
        return null;
      }
      // Durable acceptance BEFORE mutation. Shared lease prevents simultaneous
      // controllers from both loading an empty journal and replaying the write.
      await _saveOperation(state);
      if (!current()) return null;
      final result = await action();
      if (!current()) return null;
      state = _operationResult(state, result);
      try {
        await _saveOperation(state);
      } catch (_) {
        // Pending durable receipt remains conservative after a physical error.
      }
      if (current()) _DiscoverOperations.publish(lease, state);
      return result;
    } catch (error) {
      if (current()) {
        state = state.copyWith(
          stage:
              DiscoverController._isOutcomeUnknown(error) ||
                  _installRecords[keyId]?.status ==
                      DiscoverInstallStatus.outcomeUnknown
              ? DiscoverOperationStage.outcomeUnknown
              : DiscoverOperationStage.failed,
          error: _safeOperationError(error),
        );
        try {
          await _saveOperation(state);
        } catch (_) {}
        if (current()) _DiscoverOperations.publish(lease, state);
      }
      rethrow;
    } finally {
      _DiscoverOperations.finish(lease);
      _operationFlights--;
      if (_viewReleased && _operationFlights == 0 && !_disposed) dispose();
    }
  }
}
