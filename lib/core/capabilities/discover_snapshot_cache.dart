part of 'discover_controller.dart';

// Only immutable, display-safe metadata lives here. No controller, client,
// timer, auth material, detail/README body or failure message is retained.
enum _DiscoverCell {
  skillInventory,
  skillCatalogue,
  pluginInventory,
  pluginCatalogue,
  popular,
  newest,
  browse,
  forYou,
}

const _skillCells = {
  _DiscoverCell.skillInventory,
  _DiscoverCell.skillCatalogue,
  _DiscoverCell.forYou,
};
const _pluginCells = {
  _DiscoverCell.pluginInventory,
  _DiscoverCell.pluginCatalogue,
  _DiscoverCell.forYou,
};
const _publicCells = {
  _DiscoverCell.popular,
  _DiscoverCell.newest,
  _DiscoverCell.browse,
  _DiscoverCell.forYou,
};

class _DiscoverIdentity {
  int revision = 0;
  Set<_DiscoverCell> invalidated = {};
  bool resumeReads = false;
}

typedef _DiscoverCacheKey = ({
  String namespace,
  String connection,
  Object? epoch,
  _DiscoverIdentity identity,
  Object source,
  int generation,
});

class _DiscoverCellValue {
  const _DiscoverCellValue(
    this.data,
    this.savedAt,
    this.rows, [
    this.verified = true,
  ]);
  final Object data;
  final DateTime savedAt;
  final int rows;
  final bool verified;
}

class _DiscoverPresentation {
  const _DiscoverPresentation({
    required this.kind,
    required this.filter,
    required this.query,
    required this.skillSource,
    required this.pluginTier,
    required this.pluginCategory,
    required this.topics,
    required this.scroll,
  });
  final DiscoverKindFilter kind;
  final DiscoverFilterMode filter;
  final String query, skillSource, pluginTier, pluginCategory;
  final Set<DiscoverTopicCategory> topics;
  final double scroll;
}

class _DiscoverCacheEntry {
  final cells = <_DiscoverCell, _DiscoverCellValue>{};
  final presentation = <DiscoverKindFilter, _DiscoverPresentation>{};
}

class _SkillCatalogueData {
  const _SkillCatalogueData(
    this.official,
    this.sources,
    this.officialSupported,
    this.sourcesSupported,
    this.status,
  );
  final List<SkillHubEntry> official;
  final SkillHubSourcesCatalog? sources;
  final bool officialSupported, sourcesSupported;
  final DiscoverLoadStatus status;
}

class _PluginInventoryData {
  const _PluginInventoryData(this.rows, this.restart, this.disabledRestart);
  final List<PluginRecord> rows;
  final Set<String> restart, disabledRestart;
}

class _PluginCatalogueData {
  const _PluginCatalogueData(
    this.entries,
    this.removed,
    this.source,
    this.generatedAt,
    this.needsConsent,
  );
  final List<PluginCatalogEntry> entries;
  final List<RemovedPluginEntry> removed;
  final DiscoverPluginCatalogSource source;
  final String? generatedAt;
  final bool needsConsent;
}

abstract final class _DiscoverSnapshots {
  static const ttl = Duration(minutes: 5);
  static const maxOwners = 4;
  static const maxRows = 12000;
  static final entries = <_DiscoverCacheKey, _DiscoverCacheEntry>{};
  static final _identities = Expando<_DiscoverIdentity>();
  static final _sources = Expando<Object>();
  static final _observers = Expando<List<StreamSubscription<dynamic>>>();
  static final changed = ValueNotifier<int>(0);
  static final _flights = <(_DiscoverCacheKey, String, int), Future<Object>>{};
  static bool _watching = false;
  static int _authGeneration = 0;
  static bool current(_DiscoverCacheKey key) =>
      key.generation == _authGeneration &&
      ConnectionMutationBarrier.isCurrent(key.connection, key.epoch);

  static void _watch() {
    if (_watching) return;
    _watching = true;
    ConnectionMutationBarrier.addListener(() {
      final invalid = entries.keys
          .where((key) => !current(key))
          .map((key) => key.identity)
          .toSet();
      for (final id in invalid) {
        invalidate(id);
      }
    });
    HermesSignInVault.instance.addListener(clear);
    nextGenDiscoverNoticeAccepted.addListener(purgePublic);
    capabilityCatalogueMutations.listen((kind) {
      final ids = {
        ...entries.keys.map((key) => key.identity),
        ..._flights.keys.map((key) => key.$1.identity),
      };
      for (final id in ids) {
        invalidate(
          id,
          cells: kind.startsWith('skills') ? _skillCells : _pluginCells,
          resumeReads: kind.endsWith(':done'),
        );
      }
    });
  }

  static Object? sourceToken(Object? source) =>
      source == null ? null : (_sources[source] ??= Object());
  static _DiscoverCacheKey? key(DiscoverOwnerSnapshot owner, Object source) {
    final gateway = owner.gatewayIdentity;
    // An anonymous fallback has no trustworthy credential namespace.
    if (owner.authFingerprint.isEmpty ||
        owner.baseUrl.isEmpty ||
        gateway == null ||
        gateway is String ||
        gateway is num ||
        gateway is bool ||
        !owner.isBarrierCurrent()) {
      return null;
    }
    _watch();
    return (
      namespace: owner.durableOwnerKey,
      connection: owner.connectionId,
      epoch: owner.barrierEpoch,
      identity: _identities[gateway] ??= _DiscoverIdentity(),
      source: source,
      generation: _authGeneration,
    );
  }

  static void observe(
    Object gateway,
    Stream<String> events,
    Stream<void> reconnects,
  ) {
    _watch();
    final id = _identities[gateway] ??= _DiscoverIdentity();
    _observers[gateway] ??= [
      events.listen((type) {
        if (type == 'skills.changed' ||
            type == 'plugins.changed' ||
            type == 'capabilities.changed') {
          invalidate(
            id,
            cells: _DiscoverCell.values.toSet(),
            resumeReads: true,
          );
        }
      }),
      reconnects.listen(
        (_) => invalidate(
          id,
          cells: _DiscoverCell.values.toSet(),
          resumeReads: true,
        ),
      ),
    ];
  }

  static _DiscoverCacheEntry? get(_DiscoverCacheKey? key) {
    if (key == null || !current(key)) return null;
    final entry = entries.remove(key);
    if (entry != null) entries[key] = entry;
    return entry;
  }

  static _DiscoverCacheEntry _entry(_DiscoverCacheKey key) {
    final value = entries.remove(key) ?? _DiscoverCacheEntry();
    entries[key] = value;
    while (entries.length > maxOwners) {
      entries.remove(entries.keys.first);
    }
    return value;
  }

  static void put(
    _DiscoverCacheKey? key,
    _DiscoverCell cell,
    Object data,
    DateTime now,
    int rows,
  ) {
    if (key == null || rows > maxRows || !current(key)) return;
    final entry = _entry(key);
    final total = entry.cells.entries
        .where((e) => e.key != cell)
        .fold<int>(rows, (n, e) => n + e.value.rows);
    // Never truncate catalogue content merely to fit a cache.
    if (total <= maxRows) {
      entry.cells[cell] = _DiscoverCellValue(data, now, rows);
    }
  }

  static bool accepts(_DiscoverCacheKey key, _DiscoverCell cell, int rows) {
    final cached = entries[key];
    final total =
        (cached?.cells.entries
            .where((entry) => entry.key != cell)
            .fold<int>(rows, (n, entry) => n + entry.value.rows)) ??
        rows;
    return current(key) && total <= maxRows;
  }

  static void decline(_DiscoverCacheKey key, _DiscoverCell cell) {
    final old = entries[key]?.cells[cell];
    if (old != null) {
      entries[key]!.cells[cell] = _DiscoverCellValue(
        old.data,
        old.savedAt,
        old.rows,
        false,
      );
    }
  }

  static void presentation(
    _DiscoverCacheKey? key,
    DiscoverKindFilter entryKind,
    _DiscoverPresentation value,
  ) {
    if (key == null || value.query.length > 4096 || !current(key)) return;
    _entry(key).presentation[entryKind] = value;
  }

  static void invalidate(
    _DiscoverIdentity identity, {
    Set<_DiscoverCell>? cells,
    bool resumeReads = false,
  }) {
    identity.revision++;
    identity.resumeReads = resumeReads;
    identity.invalidated = cells ?? _DiscoverCell.values.toSet();
    for (final key
        in entries.keys
            .where((key) => identical(key.identity, identity))
            .toList()) {
      if (cells == null) {
        entries.remove(key);
      } else {
        final entry = entries[key]!;
        for (final cell in cells) {
          final old = entry.cells[cell];
          if (old != null) {
            entry.cells[cell] = _DiscoverCellValue(
              old.data,
              old.savedAt,
              old.rows,
              false,
            );
          }
        }
      }
    }
    changed.value++;
  }

  static void clear() {
    _authGeneration++;
    final ids = {
      ...entries.keys.map((key) => key.identity),
      ..._flights.keys.map((key) => key.$1.identity),
    };
    for (final id in ids) {
      invalidate(id);
    }
    entries.clear();
  }

  static void purgePublic() {
    for (final entry in entries.values) {
      for (final cell in _publicCells) {
        entry.cells.remove(cell);
      }
      final plugin = entry.cells[_DiscoverCell.pluginCatalogue]?.data;
      if (plugin is _PluginCatalogueData &&
          plugin.source != DiscoverPluginCatalogSource.gateway) {
        entry.cells.remove(_DiscoverCell.pluginCatalogue);
      }
    }
  }

  static Future<T> read<T extends Object>(
    _DiscoverCacheKey? key,
    String part,
    Future<T> Function() fetch,
  ) {
    if (key == null) return fetch();
    final flight = (key, part, key.identity.revision);
    final previous = _flights[flight];
    if (previous != null) return previous.then((value) => value as T);
    if (_flights.length >= 64) {
      return Future.error(
        const CapabilityException.reason(
          CapabilityFailure.theGatewayReturnedAResponseThatCouldNotBeRead,
        ),
      );
    }
    late Future<T> pending;
    pending = Future<T>.sync(fetch).whenComplete(() {
      if (identical(_flights[flight], pending)) _flights.remove(flight);
    });
    _flights[flight] = pending;
    return pending;
  }
}

SkillRecord _freezeSkill(SkillRecord v) => SkillRecord(
  name: v.name,
  description: v.description,
  enabled: v.enabled,
  locked: v.locked,
  provenance: v.provenance,
);

SkillHubEntry _freezeSkillEntry(SkillHubEntry v) => SkillHubEntry(
  name: v.name,
  description: v.description,
  source: v.source,
  identifier: v.identifier,
  trustLevel: v.trustLevel,
  repo: v.repo,
  tags: List.unmodifiable(v.tags),
  category: v.category,
  installed: v.installed,
);

SkillHubSourcesCatalog _freezeSkillSources(SkillHubSourcesCatalog v) =>
    SkillHubSourcesCatalog(
      sources: List.unmodifiable(v.sources),
      indexAvailable: v.indexAvailable,
      featured: List.unmodifiable(v.featured.map(_freezeSkillEntry)),
      installedIdentifiers: Set.unmodifiable(v.installedIdentifiers),
    );

PluginRecord _freezePlugin(PluginRecord v) => PluginRecord(
  name: v.name,
  key: v.key,
  description: v.description,
  status: v.status,
  hasDesktopHalf: v.hasDesktopHalf,
  version: v.version,
  source: v.source,
  portable: v.portable,
  catalogName: v.catalogName,
  catalogTier: v.catalogTier,
  installedSha: v.installedSha,
  catalogSha: v.catalogSha,
  catalogVersion: v.catalogVersion,
  updateAvailable: v.updateAvailable,
  updateTarget: v.updateTarget,
  pinnedSha: v.pinnedSha,
  tools: List.unmodifiable(v.tools),
  hasSettingsSchema: v.hasSettingsSchema,
  missingRequiredSettings: List.unmodifiable(v.missingRequiredSettings),
  servers: List.unmodifiable(v.servers.map(_freezeServer)),
);

PluginServerSummary _freezeServer(PluginServerSummary v) =>
    PluginServerSummary(name: v.name, state: v.state, sentence: '');

PluginCatalogEntry _freezePluginEntry(PluginCatalogEntry v) =>
    PluginCatalogEntry(
      name: v.name,
      description: v.description,
      repo: v.repo,
      sha: v.sha,
      tier: v.tier,
      category: v.category,
      topicCategories: v.topicCategories == null
          ? null
          : Set.unmodifiable(v.topicCategories!),
      title: v.title,
      maintainer: v.maintainer,
      subdir: v.subdir,
      version: v.version,
      requiresHermes: v.requiresHermes,
      docsUrl: v.docsUrl,
      platforms: List.unmodifiable(v.platforms),
      providesTools: List.unmodifiable(v.providesTools),
      providesHooks: List.unmodifiable(v.providesHooks),
      providesMiddleware: List.unmodifiable(v.providesMiddleware),
      requiresEnv: List.unmodifiable(v.requiresEnv),
      knownIssues: List.unmodifiable(v.knownIssues),
      installed: v.installed,
      installedSha: v.installedSha,
      updateAvailable: v.updateAvailable,
      runtimeStatus: v.runtimeStatus,
      imageUrl: v.imageUrl,
      screenshots: List.unmodifiable(v.screenshots),
      videoUrls: List.unmodifiable(v.videoUrls),
      tags: List.unmodifiable(v.tags),
    );

ng_discover.DiscoverCapabilities _freezeCapabilities(
  ng_discover.DiscoverCapabilities v,
) => ng_discover.DiscoverCapabilities(
  providesTools: List.unmodifiable(v.providesTools),
  providesHooks: List.unmodifiable(v.providesHooks),
  providesMiddleware: List.unmodifiable(v.providesMiddleware),
  requiresEnv: List.unmodifiable(v.requiresEnv),
  knownIssues: List.unmodifiable(v.knownIssues),
);

ng_discover.DiscoverItem _freezeItem(ng_discover.DiscoverItem v) =>
    ng_discover.DiscoverItem(
      id: v.id,
      name: v.name,
      title: v.title,
      summary: v.summary,
      description: v.description,
      kind: v.kind,
      directory: v.directory,
      tier: v.tier,
      installRequest: v.installRequest,
      categories: Set.unmodifiable(v.categories),
      rawCategories: List.unmodifiable(v.rawCategories),
      tags: List.unmodifiable(v.tags),
      imageUrl: v.imageUrl,
      screenshots: List.unmodifiable(v.screenshots),
      videoUrls: List.unmodifiable(v.videoUrls),
      docsUrl: v.docsUrl,
      maintainer: v.maintainer,
      version: v.version,
      stats: v.stats,
      createdAt: v.createdAt,
      capabilities: _freezeCapabilities(v.capabilities),
      repo: v.repo,
      subdir: v.subdir,
      sha: v.sha,
      platforms: List.unmodifiable(v.platforms),
      requiresHermes: v.requiresHermes,
      installedSha: v.installedSha,
      updateAvailable: v.updateAvailable,
      runtimeStatus: v.runtimeStatus,
      isFeatured: v.isFeatured,
    );

extension _DiscoverSnapshotLifecycle on DiscoverController {
  int get _metadataRevision => _metadataCacheKey?.identity.revision ?? 0;
  void _bindMetadataCache() {
    if (!_cacheMetadataEnabled) {
      _metadataCacheKey = null;
      return;
    }
    _metadataCacheKey = _DiscoverSnapshots.key(_owner, (
      _DiscoverSnapshots.sourceToken(_customPublicPluginFeedFetcher),
      _DiscoverSnapshots.sourceToken(_injectedCatalogClient),
      _DiscoverSnapshots.sourceToken(_injectedClawHubClient),
      _DiscoverSnapshots.sourceToken(_injectedBrowseShClient),
    ));
    _metadataIdentityRevoked = false;
    _observedMetadataRevision = _metadataRevision;
  }

  bool _freshMetadata(_DiscoverCell cell) {
    if (_metadataCacheKey == null ||
        !_DiscoverSnapshots.current(_metadataCacheKey!)) {
      return false;
    }
    final stamp = _metadataDates[cell];
    if (stamp == null) return false;
    final age = _cacheClock().difference(stamp);
    return !age.isNegative && age < _DiscoverSnapshots.ttl;
  }

  bool _canMutateMetadata(
    DiscoverKindFilter kind, {
    bool needsCatalogue = true,
  }) {
    if (!_isGatewayConnected ||
        !_owner.isBarrierCurrent() ||
        _metadataIdentityRevoked) {
      return false;
    }
    if (!_restoredMetadata && !_metadataInvalidated) return true;
    if (_loadedRegistryOwnerKey != _owner.durableOwnerKey) return false;
    if (kind == DiscoverKindFilter.all) {
      return _canMutateMetadata(
            DiscoverKindFilter.skills,
            needsCatalogue: needsCatalogue,
          ) ||
          _canMutateMetadata(
            DiscoverKindFilter.plugins,
            needsCatalogue: needsCatalogue,
          );
    }
    final skills = kind == DiscoverKindFilter.skills;
    final inventory = skills
        ? _DiscoverCell.skillInventory
        : _DiscoverCell.pluginInventory;
    final catalogue = skills
        ? _DiscoverCell.skillCatalogue
        : _DiscoverCell.pluginCatalogue;
    // Managing an existing installation needs fresh installed metadata, not a
    // successful upstream catalogue. New installs/updates still require both.
    return _freshMetadata(inventory) &&
        (!needsCatalogue || _freshMetadata(catalogue));
  }

  bool _metadataReadCurrent(
    int epoch,
    DiscoverOwnerSnapshot owner,
    int revision,
  ) =>
      isEpochCurrent(epoch, owner) &&
      revision == _metadataRevision &&
      (_metadataCacheKey == null ||
          _DiscoverSnapshots.current(_metadataCacheKey!));

  Future<T> _readMetadata<T extends Object>(
    String part,
    Future<T> Function(CapabilityAdmin) fetch,
  ) {
    final admin = _admin;
    return _DiscoverSnapshots.read(_metadataCacheKey, part, () => fetch(admin));
  }

  void _rememberMetadata(
    _DiscoverCell cell,
    Object Function() snapshot,
    int rows,
  ) {
    final key = _metadataCacheKey;
    if (_disposed || key == null || !_DiscoverSnapshots.current(key)) return;
    final now = _cacheClock();
    _metadataDates[cell] = now;
    if (_installRecords.values.any((record) => record.blocksNewInstall)) return;
    if (!_DiscoverSnapshots.accepts(key, cell, rows)) {
      _DiscoverSnapshots.decline(key, cell);
      return;
    }
    _DiscoverSnapshots.put(key, cell, snapshot(), now, rows);
  }

  void _rememberSkillInventory() => _rememberMetadata(
    _DiscoverCell.skillInventory,
    () => List<SkillRecord>.unmodifiable(_installedSkills.map(_freezeSkill)),
    _installedSkills.length,
  );
  void _rememberSkillCatalogue() {
    if (_skillsCatalogueError != null ||
        !{
          DiscoverLoadStatus.ready,
          DiscoverLoadStatus.empty,
        }.contains(_skillsCatalogueStatus)) {
      return;
    }
    final sources = _sourcesCatalog;
    _rememberMetadata(
      _DiscoverCell.skillCatalogue,
      () => _SkillCatalogueData(
        List<SkillHubEntry>.unmodifiable(
          _officialSkills.map(_freezeSkillEntry),
        ),
        sources == null ? null : _freezeSkillSources(sources),
        _officialSupported,
        _sourcesSupported,
        _skillsCatalogueStatus,
      ),
      _officialSkills.length +
          (sources?.featured.length ?? 0) +
          (sources?.installedIdentifiers.length ?? 0),
    );
  }

  void _rememberPluginInventory() => _rememberMetadata(
    _DiscoverCell.pluginInventory,
    () => _PluginInventoryData(
      List<PluginRecord>.unmodifiable(_installedPlugins.map(_freezePlugin)),
      Set<String>.unmodifiable(_pendingRestartKeys),
      Set<String>.unmodifiable(_disabledPendingRestartKeys),
    ),
    _installedPlugins.length,
  );
  void _rememberPluginCatalogue() {
    if ((!_isGatewayConnected &&
            _pluginCatalogSource !=
                DiscoverPluginCatalogSource.desktopPublicFeed) ||
        _pluginsCatalogueError != null ||
        _pluginCatalogIsStale ||
        !{
          DiscoverLoadStatus.ready,
          DiscoverLoadStatus.empty,
        }.contains(_pluginsCatalogueStatus)) {
      return;
    }
    _rememberMetadata(
      _DiscoverCell.pluginCatalogue,
      () => _PluginCatalogueData(
        List<PluginCatalogEntry>.unmodifiable(
          _pluginCatalogEntries.map(_freezePluginEntry),
        ),
        List<RemovedPluginEntry>.unmodifiable(_removedPlugins),
        _pluginCatalogSource,
        _catalogGeneratedAt,
        _pluginCatalogNeedsConsent,
      ),
      _pluginCatalogEntries.length + _removedPlugins.length,
    );
  }

  void _rememberPublic(
    _DiscoverCell cell,
    List<ng_discover.DiscoverItem> items,
  ) {
    if (!_noticeAccepted) return;
    _rememberMetadata(
      cell,
      () => List<ng_discover.DiscoverItem>.unmodifiable(items.map(_freezeItem)),
      items.length,
    );
  }

  void _saveMetadataPresentation() {
    if (_disposed || _metadataIdentityRevoked) return;
    _DiscoverSnapshots.presentation(
      _metadataCacheKey,
      _cacheEntryKind,
      _DiscoverPresentation(
        kind: _kindFilter,
        filter: _filter,
        query: _query,
        skillSource: _selectedSkillSource,
        pluginTier: _selectedPluginTier,
        pluginCategory: _selectedPluginCategory,
        topics: Set.unmodifiable(_selectedTopicCategories),
        scroll: _scrollOffset,
      ),
    );
  }

  void _restoreMetadataCache() {
    final cached = _DiscoverSnapshots.get(_metadataCacheKey);
    if (cached == null) return;
    final ui = cached.presentation[_cacheEntryKind];
    if (ui != null) {
      _kindFilter = ui.kind;
      _category =
          ui.kind == DiscoverKindFilter.plugins ||
              ui.kind == DiscoverKindFilter.tools
          ? DiscoverCategory.plugins
          : DiscoverCategory.skills;
      _filter = ui.filter;
      _query = ui.query;
      _selectedSkillSource = ui.skillSource;
      _selectedPluginTier = ui.pluginTier;
      _selectedPluginCategory = ui.pluginCategory;
      _selectedTopicCategories
        ..clear()
        ..addAll(ui.topics);
      _scrollOffset = ui.scroll;
    }
    var restored = false;
    for (final entry in cached.cells.entries) {
      final cell = entry.key;
      final data = entry.value.data;
      if (_publicCells.contains(cell) && !_noticeAccepted) continue;
      if (data is _PluginCatalogueData &&
          data.source != DiscoverPluginCatalogSource.gateway &&
          !_noticeAccepted &&
          !data.needsConsent) {
        continue;
      }
      restored = true;
      if (!entry.value.verified) _metadataInvalidated = true;
      if (entry.value.verified) _metadataDates[cell] = entry.value.savedAt;
      switch (cell) {
        case _DiscoverCell.skillInventory:
          _installedSkills = data as List<SkillRecord>;
          _skillsInstalledStatus = _installedSkills.isEmpty
              ? DiscoverLoadStatus.empty
              : DiscoverLoadStatus.ready;
        case _DiscoverCell.skillCatalogue:
          final skills = data as _SkillCatalogueData;
          _officialSkills = skills.official;
          _sourcesCatalog = skills.sources;
          _officialSupported = skills.officialSupported;
          _sourcesSupported = skills.sourcesSupported;
          _skillsCatalogueStatus = skills.status;
        case _DiscoverCell.pluginInventory:
          final plugins = data as _PluginInventoryData;
          _installedPlugins = plugins.rows;
          _pendingRestartKeys.addAll(plugins.restart);
          _disabledPendingRestartKeys.addAll(plugins.disabledRestart);
          _pluginsInstalledStatus = _installedPlugins.isEmpty
              ? DiscoverLoadStatus.empty
              : DiscoverLoadStatus.ready;
        case _DiscoverCell.pluginCatalogue:
          final plugins = data as _PluginCatalogueData;
          _pluginCatalogEntries = plugins.entries;
          _removedPlugins = plugins.removed;
          _catalogGeneratedAt = plugins.generatedAt;
          _pluginCatalogSource = plugins.source;
          _pluginCatalogNeedsConsent = plugins.needsConsent;
          _pluginCatalogIsStale = !_freshMetadata(cell);
          _pluginsCatalogueStatus = plugins.entries.isEmpty
              ? DiscoverLoadStatus.empty
              : DiscoverLoadStatus.ready;
        case _DiscoverCell.popular:
          clawHubPopularState = ng_sec.DiscoverSectionState(
            items: data as List<ng_discover.DiscoverItem>,
          );
        case _DiscoverCell.newest:
          clawHubNewState = ng_sec.DiscoverSectionState(
            items: data as List<ng_discover.DiscoverItem>,
          );
        case _DiscoverCell.browse:
          browseShState = ng_sec.DiscoverSectionState(
            items: data as List<ng_discover.DiscoverItem>,
          );
        case _DiscoverCell.forYou:
          forYouSkillsState = ng_sec.DiscoverSectionState(
            items: data as List<ng_discover.DiscoverItem>,
          );
      }
    }
    _pluginsLoadedOnce =
        _metadataDates.containsKey(_DiscoverCell.pluginInventory) &&
        _metadataDates.containsKey(_DiscoverCell.pluginCatalogue);
    _restoredMetadata = restored;
    _validateMetadataSelectors();
  }

  void _validateMetadataSelectors() {
    if (_selectedSkillSource != 'all' &&
        !(_sourcesCatalog?.sources.any((s) => s.id == _selectedSkillSource) ??
            false)) {
      _selectedSkillSource = 'all';
    }
    if (_selectedPluginCategory != 'all' &&
        !_pluginCatalogEntries.any(
          (entry) => entry.category.trim() == _selectedPluginCategory,
        )) {
      _selectedPluginCategory = 'all';
    }
  }

  void _clearUpdateEvidence() {
    _updateEvidenceEpoch++;
    _checkingSkillUpdates = false;
    _skillUpdatesChecked = false;
    _skillUpdatesError = null;
    _skillUpdates = const [];
    _checkingPluginUpdates = false;
    _pluginUpdatesChecked = false;
    _pluginUpdatesError = null;
    _pluginCheckRows = const [];
  }

  void _onMetadataInvalidated() {
    if (_disposed) return;
    // Process-wide stream observers may be registered by another route/zone.
    // A replacement consumer must own the continuations of its own refresh.
    if (!identical(Zone.current, _callbackZone)) {
      _callbackZone.run(_onMetadataInvalidated);
      return;
    }
    final key = _metadataCacheKey;
    if (_disposed || key == null) return;
    if (!_DiscoverSnapshots.current(key)) {
      _metadataIdentityRevoked = true;
      _invalidateOwnerState();
      _skillsInstalledStatus = DiscoverLoadStatus.empty;
      _skillsCatalogueStatus = DiscoverLoadStatus.empty;
      _pluginsInstalledStatus = DiscoverLoadStatus.empty;
      _pluginsCatalogueStatus = DiscoverLoadStatus.empty;
      _safeNotify();
      return;
    }
    if (_observedMetadataRevision == _metadataRevision) return;
    _observedMetadataRevision = _metadataRevision;
    _metadataInvalidated = true;
    for (final cell in key.identity.invalidated) {
      _metadataDates.remove(cell);
    }
    if (key.identity.invalidated.contains(_DiscoverCell.pluginCatalogue)) {
      _pluginCatalogIsStale = true;
    }
    _clearUpdateEvidence();
    // A superseded request will never commit its finally state.
    if (_skillsInstalledStatus == DiscoverLoadStatus.loading) {
      _skillsInstalledStatus = _installedSkills.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
    }
    if (_skillsCatalogueStatus == DiscoverLoadStatus.loading) {
      _skillsCatalogueStatus = _officialSkills.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
    }
    if (_pluginsInstalledStatus == DiscoverLoadStatus.loading) {
      _pluginsInstalledStatus = _installedPlugins.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
    }
    if (_pluginsCatalogueStatus == DiscoverLoadStatus.loading) {
      _pluginsCatalogueStatus = _pluginCatalogEntries.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
    }
    _safeNotify();
    if (key.identity.resumeReads &&
        _inFlightKeys.isEmpty &&
        _isGatewayConnected) {
      unawaited(loadInitial());
    }
  }

  Future<void> _loadMissingMetadata() async {
    if (_disposed || !_owner.isBarrierCurrent() || _metadataIdentityRevoked) {
      return;
    }
    final revision = _metadataRevision;
    await _ensureConsentLoaded();
    if (_disposed ||
        revision != _metadataRevision ||
        _metadataIdentityRevoked) {
      return;
    }
    if (!_isGatewayConnected && _restoredMetadata) {
      if (!_metadataDates.containsKey(_DiscoverCell.skillInventory)) {
        _skillsInstalledStatus = DiscoverLoadStatus.empty;
      }
      if (!_metadataDates.containsKey(_DiscoverCell.skillCatalogue)) {
        _skillsCatalogueStatus = DiscoverLoadStatus.empty;
      }
      if (!_metadataDates.containsKey(_DiscoverCell.pluginInventory)) {
        _pluginsInstalledStatus = DiscoverLoadStatus.empty;
      }
      if (!_metadataDates.containsKey(_DiscoverCell.pluginCatalogue)) {
        _pluginsCatalogueStatus = DiscoverLoadStatus.empty;
      }
      _safeNotify();
      return;
    }
    await _ensureRegistryLoaded();
    if (_disposed ||
        revision != _metadataRevision ||
        _metadataIdentityRevoked) {
      return;
    }
    final skills =
        _kindFilter == DiscoverKindFilter.skills ||
        _kindFilter == DiscoverKindFilter.all;
    final plugins = _kindFilter != DiscoverKindFilter.skills;
    if (plugins) _pluginsLoadedOnce = true;
    await Future.wait([
      if (skills && !_freshMetadata(_DiscoverCell.skillInventory))
        loadSkillsInventory(),
      if (skills && !_freshMetadata(_DiscoverCell.skillCatalogue))
        loadSkillsCatalogue(),
      if (plugins && !_freshMetadata(_DiscoverCell.pluginInventory))
        loadPluginsInventory(),
      if (plugins && !_freshMetadata(_DiscoverCell.pluginCatalogue))
        loadPluginsCatalogue(
          forceRefresh:
              _metadataInvalidated ||
              _metadataDates.containsKey(_DiscoverCell.pluginCatalogue),
        ),
      if (skills && _noticeAccepted && !_freshMetadata(_DiscoverCell.popular))
        loadClawHubPopular(),
      if (skills && _noticeAccepted && !_freshMetadata(_DiscoverCell.newest))
        loadClawHubNew(),
      if (skills && _noticeAccepted && !_freshMetadata(_DiscoverCell.browse))
        loadBrowseSh(forceRefresh: true),
    ]);
    if (_disposed) return;
    if (skills &&
        _noticeAccepted &&
        hasKnownInstalls &&
        !_freshMetadata(_DiscoverCell.forYou)) {
      await loadForYouSkills();
    }
    if (_installRecords.values.any(
      (record) => record.status == DiscoverInstallStatus.spawned,
    )) {
      await _pollActiveSpawnedSkills();
    }
  }

  Future<void> _finishMetadataMutation() async {
    if (_disposed || _metadataCacheKey == null || !_isGatewayConnected) return;
    await loadInitial();
  }
}
