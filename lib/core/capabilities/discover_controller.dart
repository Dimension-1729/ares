import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../nextgen/data/discover/directory_clients.dart' as ng_dir;
import '../../nextgen/data/discover/discover_categories.dart' as ng_cat;
import '../../nextgen/data/discover/discover_models.dart' as ng_discover;
import '../../nextgen/data/discover/discover_models.dart'
    as ng_sec
    show DiscoverSectionState;
import '../../nextgen/data/discover/discover_ranking.dart' as ng_rank;
import '../../nextgen/data/discover/plugin_catalog_client.dart'
    as ng_cat_client;
import '../../nextgen/nextgen_preferences.dart';
import '../../nextgen/nextgen_l10n.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/hermes_sign_in.dart' show HermesSignInVault;
import 'capability_admin.dart';
import 'discover_install_registry.dart';
import 'discover_models.dart';

export '../../nextgen/data/discover/discover_models.dart'
    show DiscoverSectionState;

part 'discover_snapshot_cache.dart';
part 'discover_catalogue_processing.dart';
part 'discover_operations.dart';

/// Canonical Desktop public plugin catalogue URL
/// (`apps/desktop/src/app/capabilities/catalog/catalog-data.ts:60`,
/// `website/scripts/extract-plugins.py`).
final Uri desktopPublicPluginsCatalogUri = Uri.parse(
  'https://nousresearch.github.io/hermes-agent/docs/api/plugins.json',
);

/// Default unauthenticated fetcher for Desktop's canonical public plugin feed.
/// Sends NO gateway credentials, cookies, client certificates, or custom
/// headers.
Future<PluginCatalogFeed> defaultDesktopPublicPluginFeedFetcher() async {
  final client = http.Client();
  try {
    final request = http.Request('GET', desktopPublicPluginsCatalogUri)
      ..headers['User-Agent'] = ng_cat_client.discoverUserAgent
      ..headers['Accept'] = 'application/json';
    final streamed = await client
        .send(request)
        .timeout(const Duration(seconds: 15));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CapabilityException(
        'Public plugin catalog HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return compute(parseDiscoverPublicPluginsBody, response.body);
  } finally {
    client.close();
  }
}

/// Shared state controller for the reachable Discover Skills & Plugins page.
///
/// Owns category/source/status filtering, fresh server inventory
/// reconciliation, single-flight mutation locking, lost-reply reconciliation,
/// and strict owner/account/profile/barrier epoch fencing.
class DiscoverController extends ChangeNotifier {
  DiscoverController({
    required this._admin,
    required this._owner,
    DiscoverCategory initialCategory = DiscoverCategory.skills,
    DiscoverKindFilter? initialKindFilter,
    DiscoverPublicPluginFeedFetcher? publicPluginFeedFetcher,
    DiscoverInstallRegistryStore? installRegistry,
    this._actionPollInterval = const Duration(milliseconds: 1200),
    this.onOwnerInvalidated,
    SharedPreferences? prefs,
    ng_cat_client.PluginCatalogClient? catalogClient,
    ng_dir.ClawHubClient? clawHubClient,
    ng_dir.BrowseShClient? browseShClient,
    this.cacheDirectoryProvider,
    this.searchDebounce = const Duration(milliseconds: 250),
    DateTime Function()? cacheClock,
    bool cacheMetadata = false,
    bool isGatewayConnected = true,
  }) : _cacheMetadataEnabled = cacheMetadata,
       _cacheClock = cacheClock ?? DateTime.now,
       _kindFilter =
           initialKindFilter ??
           (initialCategory == DiscoverCategory.plugins
               ? DiscoverKindFilter.plugins
               : DiscoverKindFilter.skills),
       _category = initialKindFilter != null
           ? (initialKindFilter == DiscoverKindFilter.plugins ||
                     initialKindFilter == DiscoverKindFilter.tools
                 ? DiscoverCategory.plugins
                 : DiscoverCategory.skills)
           : initialCategory,
       _customPublicPluginFeedFetcher = publicPluginFeedFetcher,
       _installRegistry =
           installRegistry ?? SharedPreferencesDiscoverInstallStore(),
       _prefs = prefs,
       _injectedCatalogClient = catalogClient,
       _injectedClawHubClient = clawHubClient,
       _injectedBrowseShClient = browseShClient,
       // Named parameter cannot be private; field stays mutable for updateBinding.
       // ignore: prefer_initializing_formals
       _isGatewayConnected = isGatewayConnected,
       _noticeAccepted = prefs != null
           ? NextGenPreferences.discoverNoticeAccepted(prefs)
           : nextGenDiscoverNoticeAccepted.value {
    _cacheEntryKind = _kindFilter;
    _bindOperations();
    _DiscoverOperations.changed.addListener(_onOperationChanged);
    _bindMetadataCache();
    _restoreMetadataCache();
    _DiscoverSnapshots.changed.addListener(_onMetadataInvalidated);
    ConnectionMutationBarrier.addListener(_onBarrierChanged);
    nextGenDiscoverNoticeAccepted.addListener(_onConsentNotifierChanged);
  }

  CapabilityAdmin _admin;
  DiscoverOwnerSnapshot _owner;
  DiscoverPublicPluginFeedFetcher? _customPublicPluginFeedFetcher;
  final DiscoverInstallRegistryStore _installRegistry;
  final Duration _actionPollInterval;
  SharedPreferences? _prefs;
  final ng_cat_client.PluginCatalogClient? _injectedCatalogClient;
  final ng_dir.ClawHubClient? _injectedClawHubClient;
  final ng_dir.BrowseShClient? _injectedBrowseShClient;
  final Future<Directory?> Function()? cacheDirectoryProvider;
  final Duration searchDebounce;
  bool _isGatewayConnected;
  final DateTime Function() _cacheClock;
  final bool _cacheMetadataEnabled;
  late final DiscoverKindFilter _cacheEntryKind;
  _DiscoverCacheKey? _metadataCacheKey;
  final _metadataDates = <_DiscoverCell, DateTime>{};
  int _observedMetadataRevision = 0;
  bool _restoredMetadata = false;
  bool _metadataInvalidated = false;
  bool _metadataIdentityRevoked = false;
  int _updateEvidenceEpoch = 0;
  double _scrollOffset = 0;
  Future<void>? _initialFlight;
  int? _initialFlightRevision;

  bool get hasCachedMetadata => _restoredMetadata;
  double get cachedScrollOffset => _scrollOffset;
  bool get catalogueActionsEnabled => _canMutateMetadata(_kindFilter);
  bool get skillActionsEnabled => _canMutateMetadata(DiscoverKindFilter.skills);
  bool get pluginActionsEnabled =>
      _canMutateMetadata(DiscoverKindFilter.plugins);
  bool get skillManagementEnabled =>
      _canMutateMetadata(DiscoverKindFilter.skills, needsCatalogue: false);
  bool get pluginManagementEnabled =>
      _canMutateMetadata(DiscoverKindFilter.plugins, needsCatalogue: false);
  static void clearCatalogueMemoryCache() => _DiscoverSnapshots.clear();
  @visibleForTesting
  static Map<String, int> get catalogueMemoryStatistics => {
    'owners': _DiscoverSnapshots.entries.length,
    'pending': _DiscoverSnapshots._flights.length,
    'rows': _DiscoverSnapshots.entries.values.fold(
      0,
      (sum, entry) =>
          sum + entry.cells.values.fold<int>(0, (n, cell) => n + cell.rows),
    ),
  };
  static void observeCatalogueChanges(
    Object gateway,
    Stream<String> events,
    Stream<void> reconnects,
  ) => _DiscoverSnapshots.observe(gateway, events, reconnects);
  void saveScrollOffset(double offset) {
    _scrollOffset = offset;
    _saveMetadataPresentation();
  }

  http.Client? _ownedHttpClient;
  ng_cat_client.PluginCatalogClient? _ownedPublicCatalogClient;
  ng_dir.ClawHubClient? _ownedClawHubClient;
  ng_dir.BrowseShClient? _ownedBrowseShClient;
  ng_cat_client.PluginCatalogClient? _gatewayCatalogCache;
  String? _gatewayCatalogCacheOwnerKey;

  /// Invoked when the bound gateway/account/profile/barrier epoch changes so
  /// any open detail sheet or confirmation dialog closes immediately.
  VoidCallback? onOwnerInvalidated;

  final Zone _callbackZone = Zone.current;
  bool _disposed = false;
  _OperationScopeKey? _operationScopeKey;
  final Object _operationToken = Object();
  int _operationFlights = 0;
  bool _viewReleased = false;
  bool _operationRefreshRunning = false;
  Object? _operationRefreshToken;
  final Map<String, DiscoverOperation> _observedOperations = {};
  int _epoch = 0;
  int _externalConsentEpoch = 0;
  bool _noticeAccepted;
  bool _consentLoaded = false;
  bool _pluginCatalogNeedsConsent = false;
  bool _pluginCatalogIsStale = false;
  Set<String> _newSinceLastVisitNames = const <String>{};
  String? _catalogGeneratedAt;

  DiscoverCategory _category;
  DiscoverKindFilter _kindFilter;
  DiscoverFilterMode _filter = DiscoverFilterMode.all;
  String _query = '';
  String _selectedSkillSource = 'all';
  String _selectedPluginTier = 'all';
  String _selectedPluginCategory = 'all';
  final Set<DiscoverTopicCategory> _selectedTopicCategories =
      <DiscoverTopicCategory>{};

  // Community / public directory section states (failure-isolated)
  ng_sec.DiscoverSectionState clawHubPopularState =
      const ng_sec.DiscoverSectionState();
  ng_sec.DiscoverSectionState clawHubNewState =
      const ng_sec.DiscoverSectionState();
  ng_sec.DiscoverSectionState browseShState =
      const ng_sec.DiscoverSectionState();
  ng_sec.DiscoverSectionState forYouSkillsState =
      const ng_sec.DiscoverSectionState();

  Timer? _searchTimer;
  int _remoteSearchGeneration = 0;
  bool _remoteExternalSearchLoading = false;
  String? _remoteExternalSearchError;
  List<DiscoverSkillItem> _remoteExternalSkillResults = const [];

  // Skills state
  DiscoverLoadStatus _skillsInstalledStatus = DiscoverLoadStatus.loading;
  String? _skillsInstalledError;
  List<SkillRecord> _installedSkills = const [];

  DiscoverLoadStatus _skillsCatalogueStatus = DiscoverLoadStatus.loading;
  String? _skillsCatalogueError;
  List<SkillHubEntry> _officialSkills = const [];
  SkillHubSourcesCatalog? _sourcesCatalog;
  bool _officialSupported = true;
  bool _sourcesSupported = true;
  bool _searchSupported = true;
  bool _previewSupported = true;

  bool _searchingSkills = false;
  bool _hasSearchedSkills = false;
  DiscoverLoadStatus _skillSearchStatus = DiscoverLoadStatus.ready;
  String? _skillSearchError;
  List<SkillHubEntry> _skillSearchResults = const [];
  List<String> _skillSearchTimedOut = const [];

  bool _checkingSkillUpdates = false;
  bool _skillUpdatesChecked = false;
  bool _skillUpdatesSupported = true;
  String? _skillUpdatesError;
  List<SkillHubUpdate> _skillUpdates = const [];

  // Plugins state
  DiscoverLoadStatus _pluginsInstalledStatus = DiscoverLoadStatus.loading;
  String? _pluginsInstalledError;
  List<PluginRecord> _installedPlugins = const [];

  DiscoverLoadStatus _pluginsCatalogueStatus = DiscoverLoadStatus.loading;
  String? _pluginsCatalogueError;
  DiscoverPluginCatalogSource _pluginCatalogSource =
      DiscoverPluginCatalogSource.none;
  List<PluginCatalogEntry> _pluginCatalogEntries = const [];
  List<RemovedPluginEntry> _removedPlugins = const [];
  bool _pluginsLoadedOnce = false;

  bool _checkingPluginUpdates = false;
  bool _pluginUpdatesChecked = false;
  bool _pluginUpdatesSupported = true;
  String? _pluginUpdatesError;
  List<PluginUpdateCheckRow> _pluginCheckRows = const [];

  // Single-flight, durable pending/spawned/uncertain, restart & post-install tracking (per epoch)
  final Set<String> _inFlightKeys = <String>{};
  final Map<String, DiscoverInstallRecord> _installRecords =
      <String, DiscoverInstallRecord>{};
  String? _loadedRegistryOwnerKey;
  Future<void>? _registryLoadFuture;
  final Map<String, Timer> _actionPollTimers = <String, Timer>{};
  final Map<String, DiscoverPostInstallNote> _postInstallNotes =
      <String, DiscoverPostInstallNote>{};
  final Set<String> _pendingRestartKeys = <String>{};
  final Set<String> _disabledPendingRestartKeys = <String>{};

  CapabilityAdmin get admin => _admin;
  DiscoverOwnerSnapshot get owner => _owner;
  int get epoch => _epoch;

  DiscoverCategory get category => _category;
  DiscoverKindFilter get kindFilter => _kindFilter;
  DiscoverFilterMode get filter => _filter;
  String get query => _query;
  String get selectedSkillSource => _selectedSkillSource;
  String get selectedPluginTier => _selectedPluginTier;
  String get selectedPluginCategory => _selectedPluginCategory;
  Set<DiscoverTopicCategory> get selectedTopicCategories =>
      Set.unmodifiable(_selectedTopicCategories);
  bool get noticeAccepted => _noticeAccepted;
  bool get pluginCatalogNeedsConsent => _pluginCatalogNeedsConsent;
  bool get pluginCatalogIsStale => _pluginCatalogIsStale;
  Set<String> get newSinceLastVisitNames => _newSinceLastVisitNames;
  String? get catalogGeneratedAt => _catalogGeneratedAt;
  bool get isGatewayConnected => _isGatewayConnected;
  bool get isSearching => _query.trim().isNotEmpty;
  bool get remoteExternalSearchLoading => _remoteExternalSearchLoading;
  String? get remoteExternalSearchError => _remoteExternalSearchError;
  bool get hasKnownInstalls =>
      _installedPlugins.isNotEmpty || _installedSkills.isNotEmpty;
  bool get showsPluginsOrTools =>
      _kindFilter == DiscoverKindFilter.all ||
      _kindFilter == DiscoverKindFilter.plugins ||
      _kindFilter == DiscoverKindFilter.tools;
  bool get showsSkills =>
      _kindFilter == DiscoverKindFilter.all ||
      _kindFilter == DiscoverKindFilter.skills;

  DiscoverLoadStatus get skillsInstalledStatus => _skillsInstalledStatus;
  String? get skillsInstalledError => _skillsInstalledError;
  List<SkillRecord> get installedSkills => _installedSkills;

  DiscoverLoadStatus get skillsCatalogueStatus => _skillsCatalogueStatus;
  String? get skillsCatalogueError => _skillsCatalogueError;
  SkillHubSourcesCatalog? get sourcesCatalog => _sourcesCatalog;
  bool get officialSupported => _officialSupported;
  bool get sourcesSupported => _sourcesSupported;
  bool get searchSupported => _searchSupported;
  bool get previewSupported => _previewSupported;

  bool get searchingSkills => _searchingSkills;
  bool get hasSearchedSkills => _hasSearchedSkills;
  DiscoverLoadStatus get skillSearchStatus => _skillSearchStatus;
  String? get skillSearchError => _skillSearchError;
  List<String> get skillSearchTimedOut => _skillSearchTimedOut;

  bool get checkingSkillUpdates => _checkingSkillUpdates;
  bool get skillUpdatesChecked => _skillUpdatesChecked;
  bool get skillUpdatesSupported => _skillUpdatesSupported;
  String? get skillUpdatesError => _skillUpdatesError;
  List<SkillHubUpdate> get skillUpdates => _skillUpdates;

  DiscoverLoadStatus get pluginsInstalledStatus => _pluginsInstalledStatus;
  String? get pluginsInstalledError => _pluginsInstalledError;
  List<PluginRecord> get installedPlugins => _installedPlugins;

  DiscoverLoadStatus get pluginsCatalogueStatus => _pluginsCatalogueStatus;
  String? get pluginsCatalogueError => _pluginsCatalogueError;
  DiscoverPluginCatalogSource get pluginCatalogSource => _pluginCatalogSource;
  List<RemovedPluginEntry> get removedPlugins => _removedPlugins;

  bool get checkingPluginUpdates => _checkingPluginUpdates;
  bool get pluginUpdatesChecked => _pluginUpdatesChecked;
  bool get pluginUpdatesSupported => _pluginUpdatesSupported;
  String? get pluginUpdatesError => _pluginUpdatesError;
  List<PluginUpdateCheckRow> get pluginCheckRows => _pluginCheckRows;

  Set<String> get pendingRestartKeys =>
      Set<String>.unmodifiable(_pendingRestartKeys);

  Set<String> get disabledPendingRestartKeys =>
      Set<String>.unmodifiable(_disabledPendingRestartKeys);

  DiscoverInstallRecord? installRecordFor(String keyId) =>
      _installRecords[keyId];

  bool isItemBusy(String keyId) =>
      (operationFor(keyId)?.busy ?? false) ||
      _inFlightKeys.contains(keyId) ||
      _installRecords[keyId]?.status == DiscoverInstallStatus.pendingDispatch ||
      _installRecords[keyId]?.status == DiscoverInstallStatus.spawned;

  bool isInstallBlocked(String keyId) =>
      _operationBlocksMutation(keyId) ||
      !(keyId.startsWith('skill:')
          ? skillActionsEnabled
          : pluginActionsEnabled) ||
      _inFlightKeys.contains(keyId) ||
      (_installRecords[keyId]?.blocksNewInstall ?? false);

  String? uncertainMessageFor(String keyId) {
    final rec = _installRecords[keyId];
    if (rec?.status == DiscoverInstallStatus.outcomeUnknown) {
      return rec!.errorMessage ?? 'Outcome unknown';
    }
    return null;
  }

  DiscoverPostInstallNote? postInstallNoteFor(String keyId) =>
      _postInstallNotes[keyId];

  bool isEpochCurrent(int capturedEpoch, DiscoverOwnerSnapshot capturedOwner) =>
      !_disposed &&
      capturedEpoch == _epoch &&
      _owner.sameTargetAs(capturedOwner) &&
      (_operationFlights == 0 ||
          _operationScopeKey == null ||
          _DiscoverOperations.current(_operationScopeKey!)) &&
      capturedOwner.isBarrierCurrent();

  bool isExternalAllowed(
    int capturedEpoch,
    DiscoverOwnerSnapshot capturedOwner,
    int capturedConsentEpoch,
  ) =>
      _noticeAccepted &&
      capturedConsentEpoch == _externalConsentEpoch &&
      isEpochCurrent(capturedEpoch, capturedOwner);

  http.Client _ensureHttpClient() => _ownedHttpClient ??= http.Client();

  ng_cat_client.PluginCatalogClient _ensurePublicCatalogClient() =>
      _injectedCatalogClient ??
      (_ownedPublicCatalogClient ??= ng_cat_client.PluginCatalogClient(
        client: _ensureHttpClient(),
        cacheDirectoryProvider: cacheDirectoryProvider,
        useCompute: true,
        cacheNamespace: 'public',
      ));

  ng_dir.ClawHubClient _ensureClawHubClient() =>
      _injectedClawHubClient ??
      (_ownedClawHubClient ??= ng_dir.ClawHubClient(
        client: _ensureHttpClient(),
      ));

  ng_dir.BrowseShClient _ensureBrowseShClient() =>
      _injectedBrowseShClient ??
      (_ownedBrowseShClient ??= ng_dir.BrowseShClient(
        client: _ensureHttpClient(),
      ));

  ng_cat_client.PluginCatalogClient _ensureGatewayCatalogCache(
    DiscoverOwnerSnapshot ownerSnapshot,
  ) {
    final ownerKey = ownerSnapshot.durableOwnerKey;
    final shortKey = ownerKey.length > 24
        ? ownerKey.substring(0, 24)
        : ownerKey;
    if (_gatewayCatalogCache != null &&
        _gatewayCatalogCacheOwnerKey == ownerKey) {
      return _gatewayCatalogCache!;
    }
    _gatewayCatalogCacheOwnerKey = ownerKey;
    return _gatewayCatalogCache = ng_cat_client.PluginCatalogClient(
      client: _ensureHttpClient(),
      cacheDirectoryProvider: cacheDirectoryProvider,
      useCompute: true,
      cacheNamespace: 'gw_$shortKey',
    );
  }

  Future<void> _ensureConsentLoaded() async {
    if (_consentLoaded) return;
    _consentLoaded = true;
    if (_prefs == null) {
      try {
        _prefs = await SharedPreferences.getInstance();
      } catch (_) {}
    }
    if (_prefs != null) {
      final persisted = NextGenPreferences.discoverNoticeAccepted(_prefs!);
      if (persisted != _noticeAccepted) {
        _noticeAccepted = persisted;
      }
    }
  }

  void _onConsentNotifierChanged() {
    if (_disposed) return;
    final next = nextGenDiscoverNoticeAccepted.value;
    if (next == _noticeAccepted) return;
    if (!next) {
      unawaited(revokeNotice(persist: false));
    } else {
      _noticeAccepted = true;
      _pluginCatalogNeedsConsent = false;
      _safeNotify();
      unawaited(loadExternalDirectories());
    }
  }

  Future<void> acceptNotice() async {
    await _ensureConsentLoaded();
    if (!_noticeAccepted) {
      _noticeAccepted = true;
      _pluginCatalogNeedsConsent = false;
      if (_prefs != null) {
        await NextGenPreferences.setDiscoverNoticeAccepted(_prefs!, true);
      } else {
        nextGenDiscoverNoticeAccepted.value = true;
      }
      _safeNotify();
    }
    await loadExternalDirectories(forceRefresh: true);
  }

  Future<void> revokeNotice({bool persist = true}) async {
    _DiscoverSnapshots.purgePublic();
    for (final cell in _publicCells) {
      _metadataDates.remove(cell);
    }
    if (_pluginCatalogSource == DiscoverPluginCatalogSource.desktopPublicFeed) {
      _metadataDates.remove(_DiscoverCell.pluginCatalogue);
    }
    _externalConsentEpoch++;
    _searchTimer?.cancel();
    _remoteSearchGeneration++;
    _noticeAccepted = false;
    _pluginCatalogNeedsConsent = false;
    clawHubPopularState = const ng_sec.DiscoverSectionState();
    clawHubNewState = const ng_sec.DiscoverSectionState();
    browseShState = const ng_sec.DiscoverSectionState();
    forYouSkillsState = const ng_sec.DiscoverSectionState();
    _remoteExternalSkillResults = const [];
    _remoteExternalSearchLoading = false;
    _remoteExternalSearchError = null;
    if (_pluginCatalogSource == DiscoverPluginCatalogSource.desktopPublicFeed) {
      _pluginCatalogEntries = const [];
      _removedPlugins = const [];
      _newSinceLastVisitNames = const <String>{};
      _catalogGeneratedAt = null;
      _pluginCatalogIsStale = false;
      _pluginCatalogSource = DiscoverPluginCatalogSource.none;
      _pluginsCatalogueStatus = DiscoverLoadStatus.empty;
      _pluginsCatalogueError = null;
    }
    (_injectedBrowseShClient ?? _ownedBrowseShClient)?.clearCache();
    unawaited(
      (_injectedCatalogClient ?? _ownedPublicCatalogClient)
              ?.clearCache()
              .catchError((_) {}) ??
          Future<void>.value(),
    );
    if (persist) {
      await _ensureConsentLoaded();
      if (_prefs != null) {
        await NextGenPreferences.setDiscoverNoticeAccepted(_prefs!, false);
      } else {
        nextGenDiscoverNoticeAccepted.value = false;
      }
    }
    _safeNotify();
  }

  void _onBarrierChanged() {
    if (_disposed) return;
    if (!_owner.isBarrierCurrent()) {
      _invalidateOwnerState();
    }
  }

  /// Re-binds controller to a new [admin] and/or [nextOwner]. If the target
  /// gateway, profile, credentials/headers, or barrier epoch changed, all old
  /// state and pending modals are invalidated before reloading.
  void updateBinding({
    required CapabilityAdmin admin,
    required DiscoverOwnerSnapshot nextOwner,
    DiscoverPublicPluginFeedFetcher? publicPluginFeedFetcher,
    bool? isGatewayConnected,
  }) {
    final fetcherChanged =
        publicPluginFeedFetcher != null &&
        publicPluginFeedFetcher != _customPublicPluginFeedFetcher;
    if (publicPluginFeedFetcher != null) {
      _customPublicPluginFeedFetcher = publicPluginFeedFetcher;
    }
    final connChanged =
        isGatewayConnected != null && isGatewayConnected != _isGatewayConnected;
    if (isGatewayConnected != null) {
      _isGatewayConnected = isGatewayConnected;
    }
    final ownerChanged =
        !_owner.sameTargetAs(nextOwner) || !_owner.isBarrierCurrent();
    _admin = admin;
    if (!ownerChanged && !fetcherChanged && !connChanged) {
      _owner = nextOwner;
      if (_metadataIdentityRevoked) {
        _bindMetadataCache();
        _restoreMetadataCache();
        unawaited(loadInitial());
      }
      return;
    }
    final oldCache = _metadataCacheKey;
    if ((ownerChanged || fetcherChanged) && oldCache != null) {
      _DiscoverSnapshots.invalidate(oldCache.identity);
    }
    _owner = nextOwner;
    _invalidateOwnerState();
    _bindMetadataCache();
    _restoreMetadataCache();
    if (connChanged && _isGatewayConnected && _metadataCacheKey != null) {
      _DiscoverSnapshots.invalidate(
        _metadataCacheKey!.identity,
        cells: _DiscoverCell.values.toSet(),
      );
    }
    unawaited(loadInitial());
  }

  void _cancelAllActionPolls() {
    for (final timer in _actionPollTimers.values) {
      timer.cancel();
    }
    _actionPollTimers.clear();
  }

  void _invalidateOwnerState() {
    _DiscoverOperations.abort(_operationScopeKey!, _operationToken);
    _bindOperations();
    _observedOperations.clear();
    _operationRefreshRunning = false;
    _operationRefreshToken = null;
    _initialFlight = null;
    _metadataDates.clear();
    _restoredMetadata = false;
    _metadataInvalidated = false;
    _scrollOffset = 0;
    _query = '';
    _filter = DiscoverFilterMode.all;
    _selectedSkillSource = 'all';
    _selectedPluginTier = 'all';
    _selectedPluginCategory = 'all';
    _selectedTopicCategories.clear();
    _mergedPluginItems = null;
    _epoch++;
    _externalConsentEpoch++;
    _searchTimer?.cancel();
    _remoteSearchGeneration++;
    _cancelAllActionPolls();
    _inFlightKeys.clear();
    _installRecords.clear();
    _loadedRegistryOwnerKey = null;
    _registryLoadFuture = null;
    _gatewayCatalogCache = null;
    _gatewayCatalogCacheOwnerKey = null;
    _postInstallNotes.clear();
    _pendingRestartKeys.clear();
    _disabledPendingRestartKeys.clear();

    _skillsInstalledStatus = DiscoverLoadStatus.loading;
    _skillsInstalledError = null;
    _installedSkills = const [];
    _skillsCatalogueStatus = DiscoverLoadStatus.loading;
    _skillsCatalogueError = null;
    _officialSkills = const [];
    _sourcesCatalog = null;
    _officialSupported = true;
    _sourcesSupported = true;
    _searchSupported = true;
    _previewSupported = true;
    _searchingSkills = false;
    _hasSearchedSkills = false;
    _skillSearchStatus = DiscoverLoadStatus.ready;
    _skillSearchError = null;
    _skillSearchResults = const [];
    _skillSearchTimedOut = const [];
    _checkingSkillUpdates = false;
    _skillUpdatesChecked = false;
    _skillUpdatesSupported = true;
    _skillUpdatesError = null;
    _skillUpdates = const [];

    _pluginsInstalledStatus = DiscoverLoadStatus.loading;
    _pluginsInstalledError = null;
    _installedPlugins = const [];
    _pluginsCatalogueStatus = DiscoverLoadStatus.loading;
    _pluginsCatalogueError = null;
    _pluginCatalogSource = DiscoverPluginCatalogSource.none;
    _pluginCatalogEntries = const [];
    _categoryEntries = null;
    _pluginCategories = const [];
    _forYouInputs = null;
    _forYouNames = const [];
    _removedPlugins = const [];
    _pluginsLoadedOnce = false;
    _pluginCatalogNeedsConsent = false;
    _pluginCatalogIsStale = false;
    _newSinceLastVisitNames = const <String>{};
    _catalogGeneratedAt = null;
    _checkingPluginUpdates = false;
    _pluginUpdatesChecked = false;
    _pluginUpdatesSupported = true;
    _pluginUpdatesError = null;
    _pluginCheckRows = const [];

    _remoteExternalSearchLoading = false;
    _remoteExternalSearchError = null;
    _remoteExternalSkillResults = const [];
    forYouSkillsState = const ng_sec.DiscoverSectionState();

    onOwnerInvalidated?.call();
    _safeNotify();
  }

  // Merging/classifying a catalogue is O(entries). Reuse it across the
  // several home-section/filter getters and view-only rebuilds. Every state
  // publication (including consent/owner invalidation) discards the snapshot.
  List<DiscoverPluginItem>? _mergedPluginItems;

  void _safeNotify() {
    _saveMetadataPresentation();
    _mergedPluginItems = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _saveMetadataPresentation();
    _DiscoverSnapshots.changed.removeListener(_onMetadataInvalidated);
    _DiscoverOperations.changed.removeListener(_onOperationChanged);
    _DiscoverOperations.abort(_operationScopeKey!, _operationToken);
    _disposed = true;
    _epoch++;
    _externalConsentEpoch++;
    _searchTimer?.cancel();
    _cancelAllActionPolls();
    _ownedHttpClient?.close();
    ConnectionMutationBarrier.removeListener(_onBarrierChanged);
    nextGenDiscoverNoticeAccepted.removeListener(_onConsentNotifierChanged);
    super.dispose();
  }

  void setCategory(DiscoverCategory next) {
    final nextKind = next == DiscoverCategory.plugins
        ? DiscoverKindFilter.plugins
        : DiscoverKindFilter.skills;
    final changed = _category != next || _kindFilter != nextKind;
    if (!changed) return;
    _category = next;
    _kindFilter = nextKind;
    _safeNotify();
    if (next == DiscoverCategory.plugins && !_pluginsLoadedOnce) {
      unawaited(loadPlugins());
    }
  }

  void setKindFilter(DiscoverKindFilter next) {
    if (_kindFilter == next) return;
    _kindFilter = next;
    // Status filtering is domain-specific; do not carry Skills/Installed into an empty Plugins domain.
    _filter = DiscoverFilterMode.all;
    _category = switch (next) {
      DiscoverKindFilter.plugins ||
      DiscoverKindFilter.tools => DiscoverCategory.plugins,
      DiscoverKindFilter.skills ||
      DiscoverKindFilter.all => DiscoverCategory.skills,
    };
    _safeNotify();
    if (_metadataCacheKey != null) {
      unawaited(loadInitial());
      return;
    }
    if ((next == DiscoverKindFilter.plugins ||
            next == DiscoverKindFilter.tools ||
            next == DiscoverKindFilter.all) &&
        !_pluginsLoadedOnce) {
      unawaited(loadPlugins());
    }
  }

  void toggleTopicCategory(DiscoverTopicCategory category) {
    if (!_selectedTopicCategories.add(category)) {
      _selectedTopicCategories.remove(category);
    }
    _safeNotify();
  }

  void clearTopicCategories() {
    if (_selectedTopicCategories.isEmpty) return;
    _selectedTopicCategories.clear();
    _safeNotify();
  }

  void setFilter(DiscoverFilterMode next) {
    if (_filter == next) return;
    _filter = next;
    _safeNotify();
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    _searchTimer?.cancel();
    _remoteSearchGeneration++;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      _hasSearchedSkills = false;
      _skillSearchResults = const [];
      _skillSearchTimedOut = const [];
      _skillSearchError = null;
      _skillSearchStatus = DiscoverLoadStatus.ready;
      _remoteExternalSearchLoading = false;
      _remoteExternalSearchError = null;
      _remoteExternalSkillResults = const [];
      _safeNotify();
      return;
    }
    // Typing filters the complete retained catalogue locally. External search
    // is an explicit submit action, not a background request per keystroke.
    _remoteExternalSearchLoading = false;
    _remoteExternalSearchError = null;
    _remoteExternalSkillResults = const [];
    _safeNotify();
  }

  Future<void> searchExternalSkills() async {
    if (!_noticeAccepted || !showsSkills || _query.trim().isEmpty) return;
    final query = _query.trim();
    final generation = ++_remoteSearchGeneration;
    final epoch = _epoch;
    final owner = _owner;
    _remoteExternalSearchLoading = true;
    _remoteExternalSearchError = null;
    _safeNotify();
    if (!isEpochCurrent(epoch, owner) ||
        generation != _remoteSearchGeneration) {
      return;
    }
    await _runExternalSkillSearch(query, generation);
  }

  Future<void> _runExternalSkillSearch(String queryText, int generation) async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final capturedConsent = _externalConsentEpoch;
    if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent) ||
        generation != _remoteSearchGeneration) {
      return;
    }
    try {
      final res = await _ensureClawHubClient().list(
        sort: 'downloads',
        search: queryText,
        limit: 25,
      );
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent) ||
          generation != _remoteSearchGeneration) {
        return;
      }
      _remoteExternalSkillResults = [
        for (final item in res.items) _skillFromDiscoverItem(item),
      ];
      _remoteExternalSearchError = null;
    } catch (error) {
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent) ||
          generation != _remoteSearchGeneration) {
        return;
      }
      _remoteExternalSkillResults = const [];
      _remoteExternalSearchError = _errorText(error);
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner) &&
          generation == _remoteSearchGeneration) {
        _remoteExternalSearchLoading = false;
        _safeNotify();
      }
    }
  }

  void setSelectedSkillSource(String sourceId) {
    if (_selectedSkillSource == sourceId) return;
    _selectedSkillSource = sourceId;
    _safeNotify();
  }

  void setSelectedPluginTier(String tier) {
    if (_selectedPluginTier == tier) return;
    _selectedPluginTier = tier;
    _safeNotify();
  }

  void setSelectedPluginCategory(String category) {
    if (_selectedPluginCategory == category) return;
    _selectedPluginCategory = category;
    _safeNotify();
  }

  void clearFilters() {
    _query = '';
    _searchTimer?.cancel();
    _remoteSearchGeneration++;
    _filter = DiscoverFilterMode.all;
    _selectedSkillSource = 'all';
    _selectedPluginTier = 'all';
    _selectedPluginCategory = 'all';
    _selectedTopicCategories.clear();
    _hasSearchedSkills = false;
    _skillSearchResults = const [];
    _skillSearchTimedOut = const [];
    _skillSearchError = null;
    _skillSearchStatus = DiscoverLoadStatus.ready;
    _remoteExternalSkillResults = const [];
    _remoteExternalSearchLoading = false;
    _remoteExternalSearchError = null;
    _safeNotify();
  }

  Future<void> _ensureRegistryLoaded({bool throwOnError = false}) async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final ownerKey = capturedOwner.durableOwnerKey;
    if (_loadedRegistryOwnerKey == ownerKey) return;
    final existing = _registryLoadFuture;
    if (existing != null) {
      await existing;
      return;
    }
    final completer = Completer<void>();
    _registryLoadFuture = completer.future;
    try {
      final loaded = await _installRegistry.loadForOwner(ownerKey);
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) {
        completer.complete();
        return;
      }
      _loadedRegistryOwnerKey = ownerKey;
      // Preserve any live in-memory records added before load completed.
      for (final entry in loaded.entries) {
        _installRecords.putIfAbsent(entry.key, () => entry.value);
        final operation = entry.value.operation;
        if (operation != null) {
          _DiscoverOperations.restore(_operationScopeKey!, operation);
        }
      }
      if (!_restoredMetadata) {
        _reconcileSkillUncertainStates();
        _reconcilePluginUncertainStates();
      }
      _safeNotify();
      completer.complete();
    } catch (error, stackTrace) {
      if (throwOnError) {
        completer.completeError(error, stackTrace);
        rethrow;
      }
      completer.complete();
    } finally {
      if (identical(_registryLoadFuture, completer.future)) {
        _registryLoadFuture = null;
      }
    }
  }

  Future<void> _persistInstallRecord(
    String ownerKey,
    DiscoverInstallRecord record, {
    required int expectedEpoch,
    required DiscoverOwnerSnapshot expectedOwner,
  }) async {
    await _installRegistry.put(ownerKey, record);
    if (isEpochCurrent(expectedEpoch, expectedOwner)) {
      _installRecords[record.keyId] = record;
      _syncInstallFeedback(record);
      _safeNotify();
    }
  }

  Future<void> _clearInstallRecord(
    String ownerKey,
    String keyId, {
    required int expectedEpoch,
    required DiscoverOwnerSnapshot expectedOwner,
  }) async {
    _actionPollTimers.remove(keyId)?.cancel();
    if (isEpochCurrent(expectedEpoch, expectedOwner)) {
      _installRecords.remove(keyId);
      _syncClearedInstallFeedback(keyId);
      _safeNotify();
    }
    try {
      await _installRegistry.remove(ownerKey, keyId);
    } catch (_) {
      // Best-effort durable cleanup after authoritative terminal confirmation.
    }
  }

  DiscoverInstallRecord? _matchingSkillRecord(
    String keyId,
    String name,
    String identifier,
  ) {
    final direct = _installRecords[keyId];
    if (direct != null) return direct;
    for (final rec in _installRecords.values) {
      if (rec.kind != 'skill') continue;
      if (rec.itemName == name ||
          (identifier.isNotEmpty && rec.identifier == identifier)) {
        return rec;
      }
    }
    return null;
  }

  DiscoverInstallRecord? _matchingPluginRecord(
    String keyId,
    String name,
    String identifier,
  ) {
    final direct = _installRecords[keyId];
    if (direct != null) return direct;
    for (final rec in _installRecords.values) {
      if (rec.kind != 'plugin') continue;
      if (rec.itemName == name ||
          rec.catalogName == name ||
          (identifier.isNotEmpty && rec.identifier == identifier)) {
        return rec;
      }
    }
    return null;
  }

  Future<void> loadInitial() {
    final revision = _metadataRevision;
    final existing = _initialFlight;
    if (existing != null && _initialFlightRevision == revision) return existing;
    late Future<void> pending;
    pending = _loadMissingMetadata().whenComplete(() {
      if (identical(_initialFlight, pending)) _initialFlight = null;
    });
    _initialFlight = pending;
    _initialFlightRevision = revision;
    return pending;
  }

  Future<void> refreshCatalogue() async {
    if (_disposed || !_owner.isBarrierCurrent()) return;
    if (_metadataIdentityRevoked) _bindMetadataCache();
    _clearUpdateEvidence();
    final active = _initialFlight;
    if (active != null && _initialFlightRevision == _metadataRevision) {
      await active;
      return;
    }
    final key = _metadataCacheKey;
    if (key != null) {
      _DiscoverSnapshots.invalidate(
        key.identity,
        cells: _DiscoverCell.values.toSet(),
      );
    }
    if (!_isGatewayConnected && _restoredMetadata) {
      _safeNotify();
      return;
    }
    if (key == null) {
      if (_kindFilter == DiscoverKindFilter.all) {
        await loadAll(forceRefresh: true);
      } else if (_kindFilter == DiscoverKindFilter.skills) {
        await loadSkills();
        if (_noticeAccepted) {
          await loadExternalSkillsDirectories(forceRefresh: true);
        }
      } else {
        await loadPlugins(forceRefresh: true);
      }
    } else {
      await loadInitial();
    }
  }

  Future<void> loadAll({bool forceRefresh = false}) async {
    await _ensureConsentLoaded();
    await _ensureRegistryLoaded();
    await Future.wait([
      loadSkills(),
      loadPlugins(forceRefresh: forceRefresh),
      if (_noticeAccepted)
        loadExternalSkillsDirectories(forceRefresh: forceRefresh),
    ]);
    if (_noticeAccepted && hasKnownInstalls) {
      await loadForYouSkills();
    }
  }

  Future<void> loadExternalDirectories({bool forceRefresh = false}) async {
    await _ensureConsentLoaded();
    if (!_noticeAccepted) return;
    await Future.wait([
      if (_pluginCatalogEntries.isEmpty ||
          _pluginCatalogNeedsConsent ||
          _pluginsCatalogueStatus != DiscoverLoadStatus.ready ||
          forceRefresh)
        loadPluginsCatalogue(forceRefresh: forceRefresh),
      loadExternalSkillsDirectories(forceRefresh: forceRefresh),
    ]);
    if (_noticeAccepted && hasKnownInstalls) {
      await loadForYouSkills();
    }
  }

  Future<void> loadExternalSkillsDirectories({
    bool forceRefresh = false,
  }) async {
    await _ensureConsentLoaded();
    if (!_noticeAccepted) return;
    await Future.wait([
      loadClawHubPopular(),
      loadClawHubNew(),
      loadBrowseSh(forceRefresh: forceRefresh),
    ]);
    if (_noticeAccepted && hasKnownInstalls) {
      await loadForYouSkills();
    }
  }

  Future<void> loadClawHubPopular() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final capturedConsent = _externalConsentEpoch;
    if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
      return;
    }
    clawHubPopularState = clawHubPopularState.copyWith(
      loading: true,
      clearError: true,
    );
    _safeNotify();
    try {
      final res = await _ensureClawHubClient().list(
        sort: 'downloads',
        limit: 25,
      );
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      clawHubPopularState = ng_sec.DiscoverSectionState(items: res.items);
      _rememberPublic(_DiscoverCell.popular, res.items);
    } catch (error) {
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      clawHubPopularState = clawHubPopularState.copyWith(
        loading: false,
        error: _errorText(error),
      );
    }
    _safeNotify();
  }

  Future<void> loadClawHubNew() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final capturedConsent = _externalConsentEpoch;
    if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
      return;
    }
    clawHubNewState = clawHubNewState.copyWith(loading: true, clearError: true);
    _safeNotify();
    try {
      final res = await _ensureClawHubClient().list(sort: 'newest', limit: 25);
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      clawHubNewState = ng_sec.DiscoverSectionState(items: res.items);
      _rememberPublic(_DiscoverCell.newest, res.items);
    } catch (error) {
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      clawHubNewState = clawHubNewState.copyWith(
        loading: false,
        error: _errorText(error),
      );
    }
    _safeNotify();
  }

  Future<void> loadBrowseSh({bool forceRefresh = false}) async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final capturedConsent = _externalConsentEpoch;
    if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
      return;
    }
    browseShState = browseShState.copyWith(loading: true, clearError: true);
    _safeNotify();
    try {
      final items = await _ensureBrowseShClient().list(
        forceRefresh: forceRefresh,
      );
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      browseShState = ng_sec.DiscoverSectionState(items: items);
      _rememberPublic(_DiscoverCell.browse, items);
    } catch (error) {
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      browseShState = browseShState.copyWith(
        loading: false,
        error: _errorText(error),
      );
    }
    _safeNotify();
  }

  Future<void> loadForYouSkills() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    final capturedConsent = _externalConsentEpoch;
    if (!(isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent) &&
            metadataRevision == _metadataRevision) ||
        !hasKnownInstalls) {
      return;
    }
    final keywords = ng_rank.topForYouKeywords(
      catalogue: [for (final p in buildPluginItems()) p.toDiscoverItem()],
      installedPlugins: [
        for (final p in _installedPlugins)
          ng_discover.InstalledPluginInfo(
            name: p.name,
            key: p.key,
            status: p.status,
            description: p.description,
            source: p.source,
            catalogName: p.catalogName,
          ),
      ],
      installedSkills: [
        for (final s in _installedSkills)
          ng_discover.InstalledSkillInfo(name: s.name),
      ],
      maxKeywords: 2,
    );
    if (keywords.isEmpty) {
      _rememberPublic(_DiscoverCell.forYou, const []);
      return;
    }
    forYouSkillsState = forYouSkillsState.copyWith(
      loading: true,
      clearError: true,
    );
    _safeNotify();
    try {
      final res = await _ensureClawHubClient().list(
        sort: 'downloads',
        search: keywords.first,
        limit: 15,
      );
      if (!(isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent) &&
          metadataRevision == _metadataRevision)) {
        return;
      }
      final installedNames = {
        for (final s in _installedSkills) s.name.toLowerCase(),
      };
      final filtered = res.items
          .where((item) => !installedNames.contains(item.name.toLowerCase()))
          .toList(growable: false);
      forYouSkillsState = ng_sec.DiscoverSectionState(items: filtered);
      _rememberPublic(_DiscoverCell.forYou, filtered);
    } catch (error) {
      if (!(isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent) &&
          metadataRevision == _metadataRevision)) {
        return;
      }
      forYouSkillsState = forYouSkillsState.copyWith(
        loading: false,
        error: _errorText(error),
      );
    }
    _safeNotify();
  }

  Future<void> loadSkills() async {
    await _ensureRegistryLoaded();
    await Future.wait([loadSkillsInventory(), loadSkillsCatalogue()]);
    await _pollActiveSpawnedSkills();
  }

  Future<void> _pollActiveSpawnedSkills() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final spawned = _installRecords.values
        .where(
          (r) =>
              r.kind == 'skill' &&
              r.status == DiscoverInstallStatus.spawned &&
              (r.actionName?.isNotEmpty ?? false),
        )
        .toList();
    for (final rec in spawned) {
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      await _reconcileSkillActionStatus(
        rec,
        capturedEpoch: capturedEpoch,
        capturedOwner: capturedOwner,
      );
    }
  }

  Future<void> loadSkillsInventory() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    if (!_isGatewayConnected) {
      _installedSkills = const [];
      _skillsInstalledStatus = DiscoverLoadStatus.empty;
      _skillsInstalledError = null;
      _safeNotify();
      return;
    }
    _skillsInstalledStatus = DiscoverLoadStatus.loading;
    _skillsInstalledError = null;
    _safeNotify();
    try {
      final skills = await _readMetadata(
        'skill-inventory',
        (admin) => admin.skills(),
      );
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      _installedSkills = skills;
      _skillsInstalledStatus = skills.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
      _skillsInstalledError = null;
      _reconcileSkillUncertainStates();
      _rememberSkillInventory();
    } catch (error) {
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      _skillsInstalledStatus = _classifyError(error);
      _skillsInstalledError = _errorText(error);
    }
    _safeNotify();
  }

  Future<void> loadSkillsCatalogue() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    if (!_isGatewayConnected) {
      _officialSkills = const [];
      _sourcesCatalog = null;
      _skillsCatalogueStatus = DiscoverLoadStatus.empty;
      _skillsCatalogueError = null;
      _safeNotify();
      return;
    }
    _skillsCatalogueStatus = DiscoverLoadStatus.loading;
    _skillsCatalogueError = null;
    _safeNotify();

    List<SkillHubEntry>? official;
    SkillHubSourcesCatalog? sources;
    Object? firstError;

    try {
      official = await _readMetadata(
        'skill-official',
        (admin) => admin.officialHubSkills(),
      );
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      _officialSupported = true;
    } catch (error) {
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      if (error is CapabilityException && error.notSupported) {
        _officialSupported = false;
      } else {
        firstError ??= error;
      }
    }

    try {
      sources = await _readMetadata(
        'skill-sources',
        (admin) => admin.skillHubSources(),
      );
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      _sourcesSupported = true;
      final validIds = {'all', for (final s in sources.sources) s.id};
      if (!validIds.contains(_selectedSkillSource)) {
        _selectedSkillSource = 'all';
      }
    } catch (error) {
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      if (error is CapabilityException && error.notSupported) {
        _sourcesSupported = false;
      } else {
        firstError ??= error;
      }
    }

    if (!_metadataReadCurrent(capturedEpoch, capturedOwner, metadataRevision)) {
      return;
    }
    if (official != null) _officialSkills = official;
    if (sources != null) _sourcesCatalog = sources;

    if (official == null && sources == null) {
      if (!_officialSupported && !_sourcesSupported) {
        _skillsCatalogueStatus = DiscoverLoadStatus.unsupported;
        _skillsCatalogueError = null;
      } else if (firstError != null) {
        _skillsCatalogueStatus = _classifyError(firstError);
        _skillsCatalogueError = _errorText(firstError);
      } else {
        _skillsCatalogueStatus = DiscoverLoadStatus.empty;
      }
    } else {
      final hasRows =
          _officialSkills.isNotEmpty ||
          (_sourcesCatalog?.featured.isNotEmpty ?? false);
      _skillsCatalogueStatus = hasRows
          ? DiscoverLoadStatus.ready
          : DiscoverLoadStatus.empty;
      if (firstError != null) {
        _skillsCatalogueError = _errorText(firstError);
      }
    }
    _rememberSkillCatalogue();
    _reconcileSkillUncertainStates();
    _safeNotify();
  }

  Future<void> searchSkillsHub(String rawQuery) async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final q = rawQuery.trim();
    _query = rawQuery;
    if (q.isEmpty) {
      _hasSearchedSkills = false;
      _skillSearchResults = const [];
      _skillSearchTimedOut = const [];
      _skillSearchError = null;
      _skillSearchStatus = DiscoverLoadStatus.ready;
      _safeNotify();
      return;
    }
    if (!_searchSupported) {
      _hasSearchedSkills = true;
      _skillSearchStatus = DiscoverLoadStatus.unsupported;
      _safeNotify();
      return;
    }
    _searchingSkills = true;
    _skillSearchError = null;
    _safeNotify();
    try {
      final results = await _admin.searchSkillsHub(
        q,
        source: _selectedSkillSource,
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      _searchingSkills = false;
      _hasSearchedSkills = true;
      _skillSearchResults = results.results;
      _skillSearchTimedOut = results.timedOut;
      _skillSearchStatus = results.results.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
    } catch (error) {
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      _searchingSkills = false;
      _hasSearchedSkills = true;
      if (error is CapabilityException && error.notSupported) {
        _searchSupported = false;
        _skillSearchStatus = DiscoverLoadStatus.unsupported;
      } else {
        _skillSearchStatus = _classifyError(error);
        _skillSearchError = _errorText(error);
      }
    }
    _safeNotify();
  }

  Future<void> checkSkillUpdates() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    final evidenceEpoch = _updateEvidenceEpoch;
    bool admitted() =>
        _metadataReadCurrent(capturedEpoch, capturedOwner, metadataRevision) &&
        evidenceEpoch == _updateEvidenceEpoch &&
        _isGatewayConnected;
    if (_checkingSkillUpdates || !admitted()) return;
    _checkingSkillUpdates = true;
    _skillUpdatesChecked = false;
    _skillUpdatesError = null;
    _safeNotify();
    try {
      final updates = await _admin.skillHubUpdates(maySend: admitted);
      if (!admitted()) return;
      _skillUpdatesChecked = true;
      _skillUpdatesSupported = true;
      _skillUpdates = updates;
    } catch (error, stack) {
      if (!admitted()) return;
      if (error is CapabilityException && error.notSupported) {
        _skillUpdatesSupported = false;
      }
      _skillUpdatesError = _updateCheckErrorText(error, stack);
    } finally {
      if (evidenceEpoch == _updateEvidenceEpoch &&
          _metadataReadCurrent(
            capturedEpoch,
            capturedOwner,
            metadataRevision,
          )) {
        _checkingSkillUpdates = false;
        _safeNotify();
      }
    }
  }

  Future<SkillHubPreview?> fetchSkillPreview(String identifier) async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    try {
      final preview = await _admin.previewHubSkill(identifier);
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      return preview;
    } on CapabilityException catch (error) {
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      if (error.notSupported) {
        _previewSupported = false;
        _safeNotify();
      }
      rethrow;
    }
  }

  Future<HubInstallResult?> installSkill(
    DiscoverSkillItem item, {
    bool force = false,
  }) => _runOperation<HubInstallResult>(
    keyId: item.keyId,
    name: item.displayName,
    verb: 'install',
    source: item.identifier,
    version: item.version ?? '',
    action: () => _installSkillNow(item, force: force),
  );

  Future<HubInstallResult?> _installSkillNow(
    DiscoverSkillItem item, {
    bool force = false,
  }) async {
    if (!_canMutateMetadata(DiscoverKindFilter.skills)) return null;
    if (force) return null;
    final keyId = item.keyId;
    final ident = item.identifier.trim().isNotEmpty
        ? item.identifier.trim()
        : item.name.trim();
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    if (_inFlightKeys.contains(keyId)) return null;

    final ownerKey = capturedOwner.durableOwnerKey;
    bool admitted() => isEpochCurrent(capturedEpoch, capturedOwner);
    var mutationPersisted = false;

    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      await _ensureRegistryLoaded(throwOnError: true);
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      final existingRecord = _matchingSkillRecord(keyId, item.name, ident);
      if (existingRecord?.blocksNewInstall ?? false) {
        return null;
      }
      final result = await _admin.installHubSkill(
        ident,
        maySend: admitted,
        beforeMutation: () async {
          if (!admitted()) throw const CapabilityException.superseded();
          await _persistInstallRecord(
            ownerKey,
            DiscoverInstallRecord(
              keyId: keyId,
              kind: 'skill',
              itemName: item.name,
              identifier: ident,
              status: DiscoverInstallStatus.pendingDispatch,
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
          mutationPersisted = true;
        },
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      if (result.scan.blocked || result.scan.caution) {
        return result;
      }
      if (result.installed) {
        _operationVerifying(keyId);
        await loadSkills();
        if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
        if (_isSkillInstalledInInventory(item.name, ident)) {
          await _clearInstallRecord(
            ownerKey,
            keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
          _postInstallNotes[keyId] = DiscoverPostInstallNote(
            itemName: item.name,
            enabled: true,
          );
        } else {
          await _persistInstallRecord(
            ownerKey,
            DiscoverInstallRecord(
              keyId: keyId,
              kind: 'skill',
              itemName: item.name,
              identifier: ident,
              status: DiscoverInstallStatus.outcomeUnknown,
              errorMessage:
                  'Install response did not reconcile with installed inventory.',
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
        }
        return result;
      }

      // Gateway skill install route returns `{ok: true, pid, name}` for a
      // spawned background child. Persist `spawned` state and track terminal
      // action completion before unlocking.
      final actionName = result.action?.trim();
      if (actionName != null && actionName.isNotEmpty) {
        final spawnedRecord = DiscoverInstallRecord(
          keyId: keyId,
          kind: 'skill',
          itemName: item.name,
          identifier: ident,
          status: DiscoverInstallStatus.spawned,
          actionName: actionName,
          pid: result.pid,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        );
        await _persistInstallRecord(
          ownerKey,
          spawnedRecord,
          expectedEpoch: capturedEpoch,
          expectedOwner: capturedOwner,
        );
        await loadSkillsInventory();
        if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
        if (_installRecords.containsKey(keyId)) {
          unawaited(
            _reconcileSkillActionStatus(
              spawnedRecord,
              capturedEpoch: capturedEpoch,
              capturedOwner: capturedOwner,
            ),
          );
        }
      } else {
        await _persistInstallRecord(
          ownerKey,
          DiscoverInstallRecord(
            keyId: keyId,
            kind: 'skill',
            itemName: item.name,
            identifier: ident,
            status: DiscoverInstallStatus.outcomeUnknown,
            errorMessage: 'Spawn acknowledgement lacked action status name.',
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
          expectedEpoch: capturedEpoch,
          expectedOwner: capturedOwner,
        );
        await loadSkillsInventory();
      }
      return result;
    } catch (error) {
      if (error is CapabilityException && error.superseded) {
        if (mutationPersisted) {
          await _clearInstallRecord(
            ownerKey,
            keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
        }
        if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
        rethrow;
      }
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      if (mutationPersisted) {
        if (_isSynchronousPreSpawnRefusal(error)) {
          await _clearInstallRecord(
            ownerKey,
            keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
        } else {
          await _persistInstallRecord(
            ownerKey,
            DiscoverInstallRecord(
              keyId: keyId,
              kind: 'skill',
              itemName: item.name,
              identifier: ident,
              status: DiscoverInstallStatus.outcomeUnknown,
              errorMessage: _errorText(error),
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
          unawaited(loadSkillsInventory());
        }
      }
      rethrow;
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  Future<void> _reconcileSkillActionStatus(
    DiscoverInstallRecord record, {
    required int capturedEpoch,
    required DiscoverOwnerSnapshot capturedOwner,
  }) async {
    final actionName = record.actionName;
    if (actionName == null || actionName.isEmpty) return;
    if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
    if (_installRecords[record.keyId]?.status !=
        DiscoverInstallStatus.spawned) {
      return;
    }

    final ownerKey = capturedOwner.durableOwnerKey;
    bool admitted() => isEpochCurrent(capturedEpoch, capturedOwner);
    try {
      final status = await _admin.actionStatus(actionName, maySend: admitted);
      if (!admitted()) return;
      if (status.running) {
        _scheduleSkillActionPoll(
          record,
          capturedEpoch: capturedEpoch,
          capturedOwner: capturedOwner,
        );
        return;
      }
      if (status.exitCode == 0) {
        await loadSkillsInventory();
        await loadSkillsCatalogue();
        if (!admitted()) return;
        if (_isSkillInstalledInInventory(record.itemName, record.identifier)) {
          await _clearInstallRecord(
            ownerKey,
            record.keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
          _postInstallNotes[record.keyId] = DiscoverPostInstallNote(
            itemName: record.itemName,
            enabled: true,
          );
          _safeNotify();
        } else {
          await _persistInstallRecord(
            ownerKey,
            DiscoverInstallRecord(
              keyId: record.keyId,
              kind: 'skill',
              itemName: record.itemName,
              identifier: record.identifier,
              status: DiscoverInstallStatus.outcomeUnknown,
              actionName: actionName,
              pid: record.pid,
              errorMessage:
                  'Install process exited 0, but skill did not appear in inventory. Refresh to confirm.',
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
        }
        return;
      }
      if (status.exitCode != null && status.exitCode != 0) {
        await loadSkillsInventory();
        if (!admitted()) return;
        if (_isSkillInstalledInInventory(record.itemName, record.identifier)) {
          await _clearInstallRecord(
            ownerKey,
            record.keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
          return;
        }
        final blocked = parseSkillInstallBlockedLines(status.lines);
        final tail = status.lines
            .where((line) => line.trim().isNotEmpty)
            .toList()
            .reversed
            .take(3)
            .toList()
            .reversed
            .join('\n')
            .trim();
        final message =
            blocked ??
            (tail.isNotEmpty
                ? tail
                : 'Skill install failed (exit code ${status.exitCode}).');
        await _persistInstallRecord(
          ownerKey,
          DiscoverInstallRecord(
            keyId: record.keyId,
            kind: 'skill',
            itemName: record.itemName,
            identifier: record.identifier,
            status: DiscoverInstallStatus.failed,
            actionName: actionName,
            pid: record.pid,
            errorMessage: message,
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
          expectedEpoch: capturedEpoch,
          expectedOwner: capturedOwner,
        );
        return;
      }

      // `running == false && exitCode == null` means the server has no record of
      // the action outcome (e.g. restarted). Keep blocked as outcome-unknown.
      await _persistInstallRecord(
        ownerKey,
        DiscoverInstallRecord(
          keyId: record.keyId,
          kind: 'skill',
          itemName: record.itemName,
          identifier: record.identifier,
          status: DiscoverInstallStatus.outcomeUnknown,
          actionName: actionName,
          pid: record.pid,
          errorMessage:
              'Gateway could not confirm skill install completion. Refresh inventory or check host before retrying.',
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
        expectedEpoch: capturedEpoch,
        expectedOwner: capturedOwner,
      );
    } catch (error) {
      if (!admitted()) return;
      if (error is CapabilityException && error.notSupported) {
        await _persistInstallRecord(
          ownerKey,
          DiscoverInstallRecord(
            keyId: record.keyId,
            kind: 'skill',
            itemName: record.itemName,
            identifier: record.identifier,
            status: DiscoverInstallStatus.outcomeUnknown,
            actionName: actionName,
            pid: record.pid,
            errorMessage:
                'Gateway does not report background install status. Refresh inventory or verify on host.',
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
          expectedEpoch: capturedEpoch,
          expectedOwner: capturedOwner,
        );
        return;
      }
      _scheduleSkillActionPoll(
        record,
        capturedEpoch: capturedEpoch,
        capturedOwner: capturedOwner,
      );
    }
  }

  void _scheduleSkillActionPoll(
    DiscoverInstallRecord record, {
    required int capturedEpoch,
    required DiscoverOwnerSnapshot capturedOwner,
  }) {
    _actionPollTimers.remove(record.keyId)?.cancel();
    if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
    _actionPollTimers[record.keyId] = Timer(_actionPollInterval, () {
      _actionPollTimers.remove(record.keyId);
      unawaited(
        _reconcileSkillActionStatus(
          record,
          capturedEpoch: capturedEpoch,
          capturedOwner: capturedOwner,
        ),
      );
    });
  }

  bool _isSkillInstalledInInventory(String name, String identifier) {
    final lowerName = name.trim().toLowerCase();
    final lowerId = identifier.trim().toLowerCase();
    final leaf = lowerId.contains('/') ? lowerId.split('/').last : lowerId;
    if (_installedSkills.any((s) {
      final sn = s.name.trim().toLowerCase();
      return sn == lowerName ||
          (lowerId.isNotEmpty && (sn == lowerId || sn == leaf));
    })) {
      return true;
    }
    if (identifier.isNotEmpty &&
        (_sourcesCatalog?.installedIdentifiers.contains(identifier) ?? false)) {
      return true;
    }
    return _officialSkills.any(
      (s) => (s.identifier == identifier || s.name == name) && s.installed,
    );
  }

  static bool _isSynchronousPreSpawnRefusal(Object error) {
    if (error is! CapabilityException || error.outcomeUnknown) return false;
    final code = error.statusCode;
    if (code != null && code >= 400 && code < 500) {
      return code != 408 && code != 429;
    }
    return false;
  }

  Future<void> setSkillEnabled(DiscoverSkillItem item, bool enabled) async {
    if (!skillManagementEnabled) return;
    final keyId = item.keyId;
    if (_inFlightKeys.contains(keyId)) return;
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      await _admin.setSkillEnabled(
        item.name,
        enabled,
        maySend: () => isEpochCurrent(capturedEpoch, capturedOwner),
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      await loadSkillsInventory();
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  Future<void> uninstallSkill(DiscoverSkillItem item) async {
    if (!skillManagementEnabled) return;
    final keyId = item.keyId;
    if (_inFlightKeys.contains(keyId)) return;
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      bool admitted() => isEpochCurrent(capturedEpoch, capturedOwner);
      if (item.hubUninstallable) {
        await _admin.uninstallHubSkill(item.name, maySend: admitted);
      } else {
        await _admin.archiveSkill(item.name, maySend: admitted);
      }
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      _postInstallNotes.remove(keyId);
      await loadSkills();
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  Future<void> updateAllHubSkills() async {
    if (!_canMutateMetadata(DiscoverKindFilter.skills)) return;
    const keyId = 'skill:__update_all__';
    if (_inFlightKeys.contains(keyId)) return;
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      await _admin.updateHubSkills(
        maySend: () => isEpochCurrent(capturedEpoch, capturedOwner),
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      await loadSkillsInventory();
      await checkSkillUpdates();
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  // ── Plugins ───────────────────────────────────────────────────────────────

  Future<void> loadPlugins({bool forceRefresh = false}) async {
    await _ensureConsentLoaded();
    await _ensureRegistryLoaded();
    _pluginsLoadedOnce = true;
    await Future.wait([
      loadPluginsInventory(),
      loadPluginsCatalogue(forceRefresh: forceRefresh),
    ]);
  }

  Future<void> loadPluginsInventory() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    if (!_isGatewayConnected) {
      _installedPlugins = const [];
      _pluginsInstalledStatus = DiscoverLoadStatus.empty;
      _pluginsInstalledError = null;
      _safeNotify();
      return;
    }
    _pluginsInstalledStatus = DiscoverLoadStatus.loading;
    _pluginsInstalledError = null;
    _safeNotify();
    try {
      final list = await _readMetadata(
        'plugin-inventory',
        (admin) => admin.plugins(),
      );
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      _installedPlugins = list;
      _pluginsInstalledStatus = list.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
      _pluginsInstalledError = null;
      _reconcilePluginUncertainStates();
      _rememberPluginInventory();
    } catch (error) {
      if (!_metadataReadCurrent(
        capturedEpoch,
        capturedOwner,
        metadataRevision,
      )) {
        return;
      }
      _pluginsInstalledStatus = _classifyError(error);
      _pluginsInstalledError = _errorText(error);
    }
    _safeNotify();
  }

  Future<void> loadPluginsCatalogue({bool forceRefresh = false}) async {
    await _ensureConsentLoaded();
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    final capturedConsent = _externalConsentEpoch;
    _pluginsCatalogueStatus = DiscoverLoadStatus.loading;
    _pluginsCatalogueError = null;
    _pluginCatalogNeedsConsent = false;
    _pluginCatalogIsStale = false;
    _validateMetadataSelectors();
    _rememberPluginCatalogue();
    _safeNotify();

    if (_isGatewayConnected) {
      try {
        final feed = await _readMetadata(
          'plugin-catalogue',
          (admin) => admin.dashboardPluginCatalog(),
        );
        if (!_metadataReadCurrent(
          capturedEpoch,
          capturedOwner,
          metadataRevision,
        )) {
          return;
        }
        _pluginCatalogEntries = feed.entries;
        _removedPlugins = feed.removed;
        _catalogGeneratedAt = feed.generatedAt;
        _pluginCatalogSource = DiscoverPluginCatalogSource.gateway;
        _pluginCatalogIsStale = false;
        _pluginsCatalogueStatus = feed.entries.isEmpty
            ? DiscoverLoadStatus.empty
            : DiscoverLoadStatus.ready;
        await _recordGatewayCatalogCache(
          capturedOwner,
          feed,
          capturedEpoch: capturedEpoch,
        );
        if (!_metadataReadCurrent(
          capturedEpoch,
          capturedOwner,
          metadataRevision,
        )) {
          return;
        }
        _reconcilePluginUncertainStates();
        _validateMetadataSelectors();
        _rememberPluginCatalogue();
        _safeNotify();
        return;
      } on CapabilityException catch (error) {
        if (!_metadataReadCurrent(
          capturedEpoch,
          capturedOwner,
          metadataRevision,
        )) {
          return;
        }
        if (error.permissionDenied) {
          _pluginsCatalogueStatus = DiscoverLoadStatus.permissionDenied;
          _pluginsCatalogueError = error.message;
          _validateMetadataSelectors();
          _rememberPluginCatalogue();
          _safeNotify();
          return;
        }
        if (!error.notSupported) {
          final restored = await _tryRestoreGatewayCatalogCache(
            capturedOwner,
            capturedEpoch: capturedEpoch,
          );
          if (!_metadataReadCurrent(
            capturedEpoch,
            capturedOwner,
            metadataRevision,
          )) {
            return;
          }
          if (!restored) {
            _pluginsCatalogueStatus = _classifyError(error);
            _pluginsCatalogueError = error.message;
          }
          _validateMetadataSelectors();
          _rememberPluginCatalogue();
          _safeNotify();
          return;
        }
      } catch (error) {
        if (!_metadataReadCurrent(
          capturedEpoch,
          capturedOwner,
          metadataRevision,
        )) {
          return;
        }
        final restored = await _tryRestoreGatewayCatalogCache(
          capturedOwner,
          capturedEpoch: capturedEpoch,
        );
        if (!_metadataReadCurrent(
          capturedEpoch,
          capturedOwner,
          metadataRevision,
        )) {
          return;
        }
        if (!restored) {
          _pluginsCatalogueStatus = _classifyError(error);
          _pluginsCatalogueError = _errorText(error);
        }
        _validateMetadataSelectors();
        _rememberPluginCatalogue();
        _safeNotify();
        return;
      }
    }

    // Gateway route unsupported (404/405/501) or disconnected:
    // CRITICAL privacy gate — NEVER contact external hosts without consent.
    if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
      _pluginCatalogNeedsConsent = true;
      _pluginCatalogSource = DiscoverPluginCatalogSource.none;
      _pluginsCatalogueStatus = DiscoverLoadStatus.empty;
      _pluginsCatalogueError = null;
      _validateMetadataSelectors();
      _rememberPluginCatalogue();
      _safeNotify();
      return;
    }

    try {
      if (_customPublicPluginFeedFetcher != null) {
        final publicFeed = await _customPublicPluginFeedFetcher!();
        if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
          return;
        }
        _pluginCatalogEntries = publicFeed.entries;
        _removedPlugins = publicFeed.removed;
        _catalogGeneratedAt = publicFeed.generatedAt;
        _pluginCatalogSource = DiscoverPluginCatalogSource.desktopPublicFeed;
        _pluginCatalogIsStale = false;
        _pluginsCatalogueStatus = publicFeed.entries.isEmpty
            ? DiscoverLoadStatus.empty
            : DiscoverLoadStatus.ready;
      } else {
        final snapshot = await _ensurePublicCatalogClient().load(
          forceRefresh: forceRefresh,
          fallbackToPluginsJson: true,
        );
        if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
          return;
        }
        _pluginCatalogEntries = [
          for (final item in snapshot.items) _pluginEntryFromDiscoverItem(item),
        ];
        _removedPlugins = [
          for (final r in snapshot.removed)
            RemovedPluginEntry(
              name: r.name,
              repo: r.repo,
              reason: r.reason,
              date: r.date,
            ),
        ];
        _newSinceLastVisitNames = snapshot.newSinceLastVisitNames;
        _catalogGeneratedAt = snapshot.generatedAt;
        _pluginCatalogIsStale = snapshot.isStale;
        _pluginCatalogSource = DiscoverPluginCatalogSource.desktopPublicFeed;
        _pluginsCatalogueStatus = _pluginCatalogEntries.isEmpty
            ? DiscoverLoadStatus.empty
            : DiscoverLoadStatus.ready;
      }
      _reconcilePluginUncertainStates();
    } catch (error) {
      if (!isExternalAllowed(capturedEpoch, capturedOwner, capturedConsent)) {
        return;
      }
      _pluginCatalogSource = DiscoverPluginCatalogSource.none;
      _pluginsCatalogueStatus = DiscoverLoadStatus.unsupported;
      _pluginsCatalogueError = _errorText(error);
    }
    _validateMetadataSelectors();
    _rememberPluginCatalogue();
    _safeNotify();
  }

  Future<void> _recordGatewayCatalogCache(
    DiscoverOwnerSnapshot ownerSnapshot,
    PluginCatalogFeed feed, {
    required int capturedEpoch,
  }) async {
    try {
      // Sanitize: persist ONLY public catalogue fields + kill-list, NEVER
      // credentials, tokens, headers, or local secret config values.
      final large = _gatewayCatalogueNeedsIsolate(feed);
      final sanitized = large
          ? await compute(_encodeGatewayCatalogue, feed)
          : _encodeGatewayCatalogue(feed);
      if (!isEpochCurrent(capturedEpoch, ownerSnapshot)) return;
      final snap = await _ensureGatewayCatalogCache(ownerSnapshot)
          .recordSanitizedCatalog(
            sanitized,
            knownNames: {for (final e in feed.entries) e.name},
            generatedAt: feed.generatedAt,
          );
      if (isEpochCurrent(capturedEpoch, ownerSnapshot)) {
        _newSinceLastVisitNames = snap.newSinceLastVisitNames;
      }
    } catch (_) {
      // Best-effort cache persistence.
    }
  }

  Future<bool> _tryRestoreGatewayCatalogCache(
    DiscoverOwnerSnapshot ownerSnapshot, {
    required int capturedEpoch,
  }) async {
    try {
      final snap = await _ensureGatewayCatalogCache(
        ownerSnapshot,
      ).readCachedSnapshot(stale: true);
      if (snap == null || !isEpochCurrent(capturedEpoch, ownerSnapshot)) {
        return false;
      }
      _pluginCatalogEntries = [
        for (final item in snap.items) _pluginEntryFromDiscoverItem(item),
      ];
      _removedPlugins = [
        for (final r in snap.removed)
          RemovedPluginEntry(
            name: r.name,
            repo: r.repo,
            reason: r.reason,
            date: r.date,
          ),
      ];
      _newSinceLastVisitNames = snap.newSinceLastVisitNames;
      _catalogGeneratedAt = snap.generatedAt;
      _pluginCatalogIsStale = true;
      _pluginCatalogSource = DiscoverPluginCatalogSource.gateway;
      _pluginsCatalogueStatus = _pluginCatalogEntries.isEmpty
          ? DiscoverLoadStatus.empty
          : DiscoverLoadStatus.ready;
      _reconcilePluginUncertainStates();
      return true;
    } catch (_) {
      return false;
    }
  }

  static PluginCatalogEntry _pluginEntryFromDiscoverItem(
    ng_discover.DiscoverItem item,
  ) => PluginCatalogEntry(
    topicCategories: item.categories,
    name: item.name,
    title: item.title,
    description: item.description,
    repo: item.repo,
    sha: item.sha,
    subdir: item.subdir,
    tier: item.tier.name,
    category: item.rawCategories.isNotEmpty
        ? item.rawCategories.first
        : 'general',
    maintainer: item.maintainer ?? '',
    version: item.version ?? '',
    requiresHermes: item.requiresHermes,
    docsUrl: item.docsUrl ?? '',
    platforms: item.platforms,
    providesTools: item.capabilities.providesTools,
    providesHooks: item.capabilities.providesHooks,
    providesMiddleware: item.capabilities.providesMiddleware,
    requiresEnv: item.capabilities.requiresEnv,
    knownIssues: item.capabilities.knownIssues,
    installedSha: item.installedSha,
    updateAvailable: item.updateAvailable,
    runtimeStatus: item.runtimeStatus,
    imageUrl: item.imageUrl,
    screenshots: item.screenshots,
    videoUrls: item.videoUrls,
    tags: item.tags,
  );

  /// Checks whether [candidate] matches any kill-list entry returned by the
  /// gateway catalogue.
  RemovedPluginEntry? findRemovedMatch(String candidate) {
    final normalized = candidate.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    final candidateRepo = DiscoverConfirmedPluginSource.normalizeRepo(
      normalized.split('#').first,
    );
    for (final entry in _removedPlugins) {
      if (entry.name.trim().toLowerCase() == normalized) return entry;
      final entryRepo = entry.repo.trim();
      if (entryRepo.isNotEmpty) {
        final normEntryRepo = DiscoverConfirmedPluginSource.normalizeRepo(
          entryRepo,
        );
        if (normEntryRepo == candidateRepo ||
            normalized.contains(normEntryRepo)) {
          return entry;
        }
      }
    }
    return null;
  }

  Future<PluginInspection> inspectPluginSource(
    String identifier, {
    String? catalogName,
  }) async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final result = await _admin.inspectPlugin(
      identifier,
      catalogName: catalogName,
      maySend: () => isEpochCurrent(capturedEpoch, capturedOwner),
    );
    if (!isEpochCurrent(capturedEpoch, capturedOwner)) {
      throw const CapabilityException.superseded();
    }
    return result;
  }

  /// Verifies before confirm or dispatch that a catalog plugin still resolves
  /// to the exact confirmed `(repo, subdir, sha)` and has not been removed on
  /// the gateway kill list (`plugins.catalog.lookup` or refreshed gateway
  /// catalogue). Throws [CapabilityException] on drift or removal.
  Future<void> verifyCatalogSourceBeforeDispatch(
    DiscoverConfirmedPluginSource confirmed, {
    required int capturedEpoch,
    required DiscoverOwnerSnapshot capturedOwner,
  }) async {
    bool admitted() => isEpochCurrent(capturedEpoch, capturedOwner);
    if (!admitted()) throw const CapabilityException.superseded();

    final localRemoved =
        findRemovedMatch(confirmed.catalogName) ??
        findRemovedMatch(confirmed.repo) ??
        findRemovedMatch(confirmed.identifier);
    if (localRemoved != null) {
      throw CapabilityException(
        localRemoved.reason.isEmpty
            ? 'Blocked from catalog: ${localRemoved.name}'
            : localRemoved.reason,
      );
    }

    try {
      final lookup = await _admin.lookupCatalogPlugin(
        confirmed.catalogName,
        maySend: admitted,
      );
      if (!admitted()) throw const CapabilityException.superseded();
      if (lookup.status == 'unknown' || lookup.status == 'invalid_name') {
        unawaited(loadPluginsCatalogue());
        throw CapabilityException(
          'Catalog entry "${confirmed.catalogName}" is unavailable or was removed from the gateway catalog.',
        );
      }
      if (lookup.status == 'found') {
        final entry = lookup.entry;
        if (entry == null || !confirmed.matchesCatalogEntry(entry)) {
          unawaited(loadPluginsCatalogue());
          throw CapabilityException(
            'Catalog source for "${confirmed.catalogName}" changed since confirmation. Refresh and confirm the updated source.',
          );
        }
        return;
      }
    } on CapabilityException catch (error) {
      if (error.superseded) rethrow;
      if (!error.pluginActionUnsupported) rethrow;
    }

    if (_pluginCatalogSource == DiscoverPluginCatalogSource.gateway) {
      final feed = await _admin.dashboardPluginCatalog(maySend: admitted);
      if (!admitted()) throw const CapabilityException.superseded();
      _pluginCatalogEntries = feed.entries;
      _removedPlugins = feed.removed;
      _safeNotify();
      final refreshedRemoved =
          findRemovedMatch(confirmed.catalogName) ??
          findRemovedMatch(confirmed.repo) ??
          findRemovedMatch(confirmed.identifier);
      if (refreshedRemoved != null) {
        throw CapabilityException(
          refreshedRemoved.reason.isEmpty
              ? 'Blocked from catalog: ${refreshedRemoved.name}'
              : refreshedRemoved.reason,
        );
      }
      final match = feed.entries
          .where((e) => e.name == confirmed.catalogName)
          .firstOrNull;
      if (match == null || !confirmed.matchesCatalogEntry(match)) {
        throw CapabilityException(
          'Catalog source for "${confirmed.catalogName}" changed since confirmation. Refresh and confirm the updated source.',
        );
      }
    }
  }

  Future<PluginInstallOutcome?> installPlugin({
    String identifier = '',
    String? catalogName,
    String? ref,
    String? inspectedSha,
    bool force = false,
    bool enable = true,
  }) => _runOperation<PluginInstallOutcome>(
    keyId:
        'plugin:${catalogName?.trim().isNotEmpty == true ? catalogName!.trim() : identifier.trim()}',
    name: catalogName ?? identifier,
    verb: 'install',
    source: identifier,
    ref: ref ?? inspectedSha ?? '',
    action: () => _installPluginNow(
      identifier: identifier,
      catalogName: catalogName,
      ref: ref,
      inspectedSha: inspectedSha,
      force: force,
      enable: enable,
    ),
  );

  Future<PluginInstallOutcome?> _installPluginNow({
    String identifier = '',
    String? catalogName,
    String? ref,
    String? inspectedSha,
    bool force = false,
    bool enable = true,
  }) async {
    if (!_canMutateMetadata(DiscoverKindFilter.plugins)) return null;
    final cleanCatalog = catalogName?.trim();
    final trimmedId = identifier.trim();
    final itemName = (cleanCatalog != null && cleanCatalog.isNotEmpty)
        ? cleanCatalog
        : trimmedId;
    final keyId = 'plugin:$itemName';
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    if (_inFlightKeys.contains(keyId)) return null;

    final ownerKey = capturedOwner.durableOwnerKey;
    bool admitted() => isEpochCurrent(capturedEpoch, capturedOwner);
    var mutationPersisted = false;

    _inFlightKeys.add(keyId);
    _safeNotify();

    try {
      await _ensureRegistryLoaded(throwOnError: true);
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      final existingRecord = _matchingPluginRecord(keyId, itemName, trimmedId);
      if (existingRecord?.blocksNewInstall ?? false) {
        return null;
      }
      await _persistInstallRecord(
        ownerKey,
        DiscoverInstallRecord(
          keyId: keyId,
          kind: 'plugin',
          itemName: itemName,
          identifier: trimmedId,
          catalogName: cleanCatalog,
          status: DiscoverInstallStatus.pendingDispatch,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
        expectedEpoch: capturedEpoch,
        expectedOwner: capturedOwner,
      );
      mutationPersisted = true;

      // When an exact identifier (`repo#subdir`) is known, omit `catalogName`
      // so the gateway cannot dynamically override `identifier` server-side.
      final outcome = await _admin.installPluginDetailed(
        identifier: trimmedId,
        catalogName: trimmedId.isNotEmpty ? null : cleanCatalog,
        ref: ref,
        inspectedSha: inspectedSha,
        force: force,
        enable: enable,
        maySend: admitted,
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      if (outcome.ok) {
        await _clearInstallRecord(
          ownerKey,
          keyId,
          expectedEpoch: capturedEpoch,
          expectedOwner: capturedOwner,
        );
        final effectiveName = outcome.pluginName ?? itemName;
        final needsRestart =
            outcome.restartRequired || outcome.missingDependencies.isNotEmpty;
        final note = DiscoverPostInstallNote(
          itemName: effectiveName,
          enabled: outcome.enabled ?? enable,
          restartRequired: needsRestart,
          gatewayReloaded: outcome.gatewayReloaded,
          missingEnv: outcome.missingEnv,
          knownIssues: outcome.knownIssues,
          warnings: outcome.warnings,
          missingDependencies: outcome.missingDependencies,
          liveSkills: outcome.liveSkills,
          liveMcpServers: outcome.liveMcpServers,
          deferredKinds: outcome.deferredKinds,
          loadError: outcome.loadError == null
              ? null
              : redactLogText(outcome.loadError!),
        );
        _operationVerifying(keyId);
        await loadPluginsInventory();
        if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
        if (needsRestart) {
          _pendingRestartKeys.add(effectiveName);
          _pendingRestartKeys.add(itemName);
        }
        _postInstallNotes[keyId] = note;
        _postInstallNotes['plugin:$effectiveName'] = note;
      } else {
        await _clearInstallRecord(
          ownerKey,
          keyId,
          expectedEpoch: capturedEpoch,
          expectedOwner: capturedOwner,
        );
      }
      return outcome;
    } catch (error) {
      if (error is CapabilityException && error.superseded) {
        if (mutationPersisted) {
          await _clearInstallRecord(
            ownerKey,
            keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
        }
        if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
        rethrow;
      }
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      if (mutationPersisted) {
        if (error is CapabilityException &&
            !error.outcomeUnknown &&
            !_isOutcomeUnknown(error) &&
            error.rpcCode != null) {
          await _clearInstallRecord(
            ownerKey,
            keyId,
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
        } else {
          await _persistInstallRecord(
            ownerKey,
            DiscoverInstallRecord(
              keyId: keyId,
              kind: 'plugin',
              itemName: itemName,
              identifier: trimmedId,
              catalogName: cleanCatalog,
              status: DiscoverInstallStatus.outcomeUnknown,
              errorMessage: _errorText(error),
              updatedAtMs: DateTime.now().millisecondsSinceEpoch,
            ),
            expectedEpoch: capturedEpoch,
            expectedOwner: capturedOwner,
          );
          // Keep the uncertain receipt visible. The feedback's read-only
          // Check action reconciles inventory; never replay this install.
        }
      }
      rethrow;
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  Future<PluginToggleOutcome?> togglePlugin(
    DiscoverPluginItem item,
    bool enable,
  ) async {
    if (!pluginManagementEnabled) return null;
    final record = item.installedRecord;
    final key = record?.key.trim() ?? '';
    final keyId = item.keyId;
    if (_inFlightKeys.contains(keyId)) return null;
    if (key.isEmpty) {
      throw const CapabilityException.reason(
        CapabilityFailure.thisGatewayDidNotGiveThePluginAStableKey,
      );
    }
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      final outcome = await _admin.togglePluginDetailed(
        key,
        enable,
        maySend: () => isEpochCurrent(capturedEpoch, capturedOwner),
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      final needsRestart =
          outcome.restartRequired || outcome.missingDependencies.isNotEmpty;
      final resolvedNames = <String>{
        key,
        item.name,
        if (outcome.name != null && outcome.name!.isNotEmpty) outcome.name!,
      };
      if (needsRestart) {
        _pendingRestartKeys.addAll(resolvedNames);
        if (!enable) {
          _disabledPendingRestartKeys.addAll(resolvedNames);
        } else {
          _disabledPendingRestartKeys.removeAll(resolvedNames);
        }
      } else if (outcome.gatewayReloaded) {
        _pendingRestartKeys.removeAll(resolvedNames);
        _disabledPendingRestartKeys.removeAll(resolvedNames);
      }
      if (outcome.missingDependencies.isNotEmpty || needsRestart) {
        final priorNote = _postInstallNotes[keyId];
        _postInstallNotes[keyId] = DiscoverPostInstallNote(
          itemName: outcome.name ?? item.name,
          enabled: enable,
          restartRequired: needsRestart,
          gatewayReloaded: outcome.gatewayReloaded,
          missingEnv: priorNote?.missingEnv ?? const [],
          knownIssues: priorNote?.knownIssues ?? const [],
          warnings: priorNote?.warnings ?? const [],
          missingDependencies: outcome.missingDependencies,
          liveSkills: priorNote?.liveSkills ?? const [],
          liveMcpServers: priorNote?.liveMcpServers ?? const [],
          deferredKinds: priorNote?.deferredKinds ?? const [],
        );
      }
      await loadPluginsInventory();
      return outcome;
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  Future<void> removePlugin(DiscoverPluginItem item) async {
    if (!pluginManagementEnabled) return;
    if (!item.removable) return;
    final keyId = item.keyId;
    if (_inFlightKeys.contains(keyId)) return;
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      final targetName = item.installedRecord?.name ?? item.name;
      await _admin.removePlugin(
        targetName,
        maySend: () => isEpochCurrent(capturedEpoch, capturedOwner),
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return;
      _pendingRestartKeys.remove(item.installedRecord?.key);
      _pendingRestartKeys.remove(targetName);
      _pendingRestartKeys.remove(item.name);
      _disabledPendingRestartKeys.remove(item.installedRecord?.key);
      _disabledPendingRestartKeys.remove(targetName);
      _disabledPendingRestartKeys.remove(item.name);
      _postInstallNotes.remove(keyId);
      _postInstallNotes.remove('plugin:$targetName');
      await loadPluginsInventory();
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  Future<void> checkPluginUpdates() async {
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    final metadataRevision = _metadataRevision;
    final evidenceEpoch = _updateEvidenceEpoch;
    bool admitted() =>
        _metadataReadCurrent(capturedEpoch, capturedOwner, metadataRevision) &&
        evidenceEpoch == _updateEvidenceEpoch &&
        _isGatewayConnected;
    if (_checkingPluginUpdates || !admitted()) return;
    _checkingPluginUpdates = true;
    _pluginUpdatesChecked = false;
    _pluginUpdatesError = null;
    _safeNotify();
    try {
      final rows = await _admin.checkPluginUpdates(maySend: admitted);
      if (!admitted()) return;
      _pluginUpdatesSupported = true;
      _pluginCheckRows = rows;
      // Keep the operation single-flight through its inventory refresh. A
      // second click must not duplicate per-plugin remote checks in this gap.
      await loadPluginsInventory();
      if (!admitted()) return;
      _pluginUpdatesChecked = true;
    } catch (error, stack) {
      if (!admitted()) return;
      if (error is CapabilityException && error.pluginActionUnsupported) {
        _pluginUpdatesSupported = false;
      }
      _pluginUpdatesError = _updateCheckErrorText(error, stack);
    } finally {
      if (evidenceEpoch == _updateEvidenceEpoch &&
          _metadataReadCurrent(
            capturedEpoch,
            capturedOwner,
            metadataRevision,
          )) {
        _checkingPluginUpdates = false;
        _safeNotify();
      }
    }
  }

  static String _updateCheckErrorText(Object error, StackTrace stack) {
    if (error is Error) {
      // Unexpected programmer errors remain visible to Flutter diagnostics;
      // never report a remote response body, URL or credential as the error.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: StateError(
            'Unexpected Discover update check failure (${error.runtimeType})',
          ),
          stack: stack,
          library: 'Discover update checking',
        ),
      );
    }
    final status = error is CapabilityException ? error.statusCode : null;
    final code = error is CapabilityException ? error.rpcCode : null;
    final detail = status != null
        ? ' (HTTP $status)'
        : code != null
        ? ' (RPC $code)'
        : '';
    return '${ngL.ng_discover_update_check_unavailable}$detail';
  }

  Future<PluginMutation?> updatePlugin(
    DiscoverPluginItem item, {
    bool force = false,
    bool acceptCapabilities = false,
  }) => _runOperation<PluginMutation>(
    keyId: item.keyId,
    name: item.displayName,
    verb: 'update',
    source: item.repo,
    version: item.version,
    ref: item.sha,
    action: () => _updatePluginNow(
      item,
      force: force,
      acceptCapabilities: acceptCapabilities,
    ),
  );

  Future<PluginMutation?> _updatePluginNow(
    DiscoverPluginItem item, {
    bool force = false,
    bool acceptCapabilities = false,
  }) async {
    if (!_canMutateMetadata(DiscoverKindFilter.plugins)) return null;
    final keyId = item.keyId;
    if (_inFlightKeys.contains(keyId)) return null;
    final capturedEpoch = _epoch;
    final capturedOwner = _owner;
    _inFlightKeys.add(keyId);
    _safeNotify();
    try {
      final targetName = item.installedRecord?.name ?? item.name;
      final result = await _admin.updatePlugin(
        targetName,
        force: force,
        acceptCapabilities: acceptCapabilities,
        maySend: () => isEpochCurrent(capturedEpoch, capturedOwner),
      );
      if (!isEpochCurrent(capturedEpoch, capturedOwner)) return null;
      if (result.ok) {
        final effectiveName = result.name ?? targetName;
        final hasLoadError = result.loadError?.trim().isNotEmpty ?? false;
        final needsRestart =
            result.restartRequired ||
            result.missingDependencies.isNotEmpty ||
            hasLoadError;
        final resolvedNames = <String>{
          if ((item.installedRecord?.key ?? '').isNotEmpty)
            item.installedRecord!.key,
          targetName,
          item.name,
          effectiveName,
        };
        if (needsRestart) {
          _pendingRestartKeys.addAll(resolvedNames);
        } else if (result.gatewayReloaded &&
            !result.unchanged &&
            result.missingDependencies.isEmpty &&
            !hasLoadError) {
          _pendingRestartKeys.removeAll(resolvedNames);
          _disabledPendingRestartKeys.removeAll(resolvedNames);
        }
        final priorNote = _postInstallNotes[keyId];
        final note = DiscoverPostInstallNote(
          itemName: effectiveName,
          enabled: item.enabled,
          restartRequired: needsRestart,
          gatewayReloaded: result.gatewayReloaded,
          missingEnv:
              item.installedRecord?.missingRequiredSettings ??
              priorNote?.missingEnv ??
              const [],
          knownIssues: priorNote?.knownIssues ?? const [],
          warnings: result.warnings,
          missingDependencies: result.missingDependencies,
          liveSkills: result.liveSkills,
          liveMcpServers: result.liveMcpServers,
          deferredKinds: result.deferredKinds,
          loadError: result.loadError == null
              ? null
              : redactLogText(result.loadError!),
        );
        _postInstallNotes[keyId] = note;
        _postInstallNotes['plugin:$effectiveName'] = note;
        _operationVerifying(keyId);
        await loadPluginsInventory();
      }
      return result;
    } finally {
      if (isEpochCurrent(capturedEpoch, capturedOwner)) {
        _inFlightKeys.remove(keyId);
        _safeNotify();
        if (_metadataCacheKey != null) await _finishMetadataMutation();
      }
    }
  }

  // ── Merged view lists ─────────────────────────────────────────────────────

  List<PluginCatalogEntry>? _categoryEntries;
  List<String> _pluginCategories = const [];

  List<String> get availablePluginCategories {
    if (identical(_categoryEntries, _pluginCatalogEntries)) {
      return _pluginCategories;
    }
    final set = <String>{
      for (final e in _pluginCatalogEntries)
        if (e.category.trim().isNotEmpty) e.category.trim(),
    };
    _categoryEntries = _pluginCatalogEntries;
    return _pluginCategories = List.unmodifiable(set.toList()..sort());
  }

  List<DiscoverSkillItem> buildSkillItems() {
    final installedByName = <String, SkillRecord>{
      for (final s in _installedSkills) s.name: s,
    };
    final installedHubIds = <String>{...?_sourcesCatalog?.installedIdentifiers};
    final updatableNames = <String>{for (final u in _skillUpdates) u.name};
    final updatableIds = <String>{
      for (final u in _skillUpdates)
        if (u.identifier.trim().isNotEmpty) u.identifier.trim(),
    };

    final merged = <String, DiscoverSkillItem>{};

    void addHubEntry(SkillHubEntry entry, {bool featured = false}) {
      final rec = installedByName[entry.name];
      final byId =
          entry.installed ||
          (entry.identifier.isNotEmpty &&
              installedHubIds.contains(entry.identifier));
      final itemKeyId = entry.identifier.isNotEmpty
          ? 'skill:${entry.identifier}'
          : 'skill:${entry.name}';
      final item = DiscoverSkillItem(
        name: entry.name,
        description: entry.description,
        source: entry.source,
        identifier: entry.identifier,
        trustLevel: entry.trustLevel,
        category: entry.category,
        repo: entry.repo,
        tags: entry.tags,
        installedRecord: rec,
        installedByHubId: byId,
        updateAvailable:
            updatableNames.contains(entry.name) ||
            (entry.identifier.isNotEmpty &&
                updatableIds.contains(entry.identifier)),
        isFeatured: featured,
        installState: _matchingSkillRecord(
          itemKeyId,
          entry.name,
          entry.identifier,
        ),
      );
      final mapKey = item.identifier.isNotEmpty
          ? 'id:${item.identifier}'
          : 'name:${item.name}';
      merged[mapKey] = item;
    }

    if (_hasSearchedSkills && _searchSupported) {
      for (final entry in _skillSearchResults) {
        addHubEntry(entry);
      }
    } else {
      for (final entry in _officialSkills) {
        addHubEntry(entry);
      }
      for (final entry
          in _sourcesCatalog?.featured ?? const <SkillHubEntry>[]) {
        addHubEntry(entry, featured: true);
      }
    }

    // Append installed skills not already represented in the catalogue slice.
    final representedNames = <String>{
      for (final item in merged.values) item.name,
    };
    for (final rec in _installedSkills) {
      if (representedNames.contains(rec.name)) continue;
      merged['installed:${rec.name}'] = DiscoverSkillItem(
        name: rec.name,
        description: rec.description,
        source: rec.provenance.isEmpty ? 'installed' : rec.provenance,
        identifier: '',
        trustLevel: rec.provenance,
        installedRecord: rec,
        updateAvailable: updatableNames.contains(rec.name),
        installState: _matchingSkillRecord('skill:${rec.name}', rec.name, ''),
      );
    }

    final q = _query.trim().toLowerCase();
    return merged.values.where((item) {
      if (_filter == DiscoverFilterMode.available && item.installed) {
        return false;
      }
      if (_filter == DiscoverFilterMode.installed && !item.installed) {
        return false;
      }
      if (_selectedSkillSource != 'all' &&
          !(_hasSearchedSkills && _searchSupported)) {
        if (item.source != _selectedSkillSource) return false;
      }
      if (_selectedTopicCategories.isNotEmpty &&
          !_selectedTopicCategories.any(
            item.effectiveTopicCategories.contains,
          )) {
        return false;
      }
      if (q.isNotEmpty && !(_hasSearchedSkills && _searchSupported)) {
        final haystack = [
          item.name,
          item.displayName,
          item.description,
          item.source,
          item.identifier,
          item.category ?? '',
          ...item.tags,
        ].join(' ').toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  DiscoverSkillItem _skillFromDiscoverItem(ng_discover.DiscoverItem item) {
    final identifier =
        item.installRequest is ng_discover.DiscoverSkillInstallRequest
        ? (item.installRequest as ng_discover.DiscoverSkillInstallRequest)
              .identifier
        : item.name;
    final rec = _installedSkills
        .where(
          (s) =>
              s.name.toLowerCase() == item.name.toLowerCase() ||
              s.name.toLowerCase() == identifier.toLowerCase(),
        )
        .firstOrNull;
    final installedHubIds = <String>{...?_sourcesCatalog?.installedIdentifiers};
    final byId = installedHubIds.contains(identifier);
    final source = switch (item.directory) {
      ng_discover.DiscoverDirectory.clawhub => 'clawhub',
      ng_discover.DiscoverDirectory.browseSh => 'browse-sh',
      ng_discover.DiscoverDirectory.hermesHub => 'hermes-index',
      ng_discover.DiscoverDirectory.hermesCatalogue => 'hermes-catalogue',
    };
    final trust = switch (item.tier) {
      ng_discover.DiscoverTier.official => 'official',
      ng_discover.DiscoverTier.verified => 'verified',
      ng_discover.DiscoverTier.community => 'community',
      ng_discover.DiscoverTier.unknown => 'unknown',
    };
    return DiscoverSkillItem(
      name: item.name,
      title: item.title,
      summary: item.summary,
      description: item.description,
      source: source,
      identifier: identifier,
      trustLevel: trust,
      category: item.rawCategories.isNotEmpty ? item.rawCategories.first : null,
      repo: item.repo,
      tags: item.tags,
      installedRecord: rec,
      installedByHubId: byId,
      installState: _matchingSkillRecord(
        'skill:$identifier',
        item.name,
        identifier,
      ),
      docsUrl: item.docsUrl,
      maintainer: item.maintainer,
      version: item.version,
      stats: item.stats,
      createdAt: item.createdAt,
      imageUrl: item.imageUrl,
      screenshots: item.screenshots,
      videoUrls: item.videoUrls,
      topicCategories: item.categories,
      directory: item.directory,
      tier: item.tier,
    );
  }

  bool _matchesSkillViewFilters(DiscoverSkillItem item) {
    if (_filter == DiscoverFilterMode.available && item.installed) {
      return false;
    }
    if (_filter == DiscoverFilterMode.installed && !item.installed) {
      return false;
    }
    if (_selectedSkillSource != 'all' && item.source != _selectedSkillSource) {
      return false;
    }
    if (_selectedTopicCategories.isNotEmpty &&
        !_selectedTopicCategories.any(item.effectiveTopicCategories.contains)) {
      return false;
    }
    return true;
  }

  bool _matchesPluginViewFilters(
    DiscoverPluginItem item, {
    bool toolsOnly = false,
  }) {
    if (toolsOnly && !item.isTool) return false;
    if (_filter == DiscoverFilterMode.available && item.installed) {
      return false;
    }
    if (_filter == DiscoverFilterMode.installed && !item.installed) {
      return false;
    }
    if (_selectedPluginTier != 'all' && item.tier != _selectedPluginTier) {
      return false;
    }
    if (_selectedPluginCategory != 'all' &&
        item.category != _selectedPluginCategory) {
      return false;
    }
    if (_selectedTopicCategories.isNotEmpty &&
        !_selectedTopicCategories.any(item.effectiveTopicCategories.contains)) {
      return false;
    }
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      final haystack = [
        item.name,
        item.title,
        item.description,
        item.tier,
        item.category,
        item.maintainer,
        item.repo,
        ...item.tags,
        ...item.providesTools,
      ].join(' ').toLowerCase();
      if (!words.every(haystack.contains)) return false;
    }
    return true;
  }

  List<DiscoverPluginItem> get officialAndVerifiedPluginItems =>
      buildPluginItems()
          .where(
            (i) =>
                i.discoverTier == ng_discover.DiscoverTier.official ||
                i.discoverTier == ng_discover.DiscoverTier.verified,
          )
          .toList(growable: false);

  List<DiscoverPluginItem> get newCataloguePluginItems =>
      _newSinceLastVisitNames.isEmpty
      ? const []
      : buildPluginItems()
            .where((i) => _newSinceLastVisitNames.contains(i.name))
            .toList(growable: false);

  List<DiscoverSkillItem> get popularSkillsItems {
    if (!_noticeAccepted) return const [];
    final merged = ng_rank.mergeSkillSearchResults(
      clawhubResults: clawHubPopularState.items,
      browseShResults: browseShState.items.take(25).toList(growable: false),
    );
    return [
      for (final item in merged) _skillFromDiscoverItem(item),
    ].where(_matchesSkillViewFilters).toList(growable: false);
  }

  List<DiscoverSkillItem> get newSkillsItems {
    if (!_noticeAccepted) return const [];
    return [
      for (final item in clawHubNewState.items) _skillFromDiscoverItem(item),
    ].where(_matchesSkillViewFilters).toList(growable: false);
  }

  List<DiscoverSkillItem> get browseShSkillItems {
    if (!_noticeAccepted) return const [];
    return [
      for (final item in browseShState.items) _skillFromDiscoverItem(item),
    ].where(_matchesSkillViewFilters).toList(growable: false);
  }

  (List<PluginCatalogEntry>, List<PluginRecord>, List<SkillRecord>)?
  _forYouInputs;
  List<String> _forYouNames = const [];

  ({List<DiscoverPluginItem> pluginsAndTools, List<DiscoverSkillItem> skills})
  get forYouRecommendations {
    if (!hasKnownInstalls) {
      _forYouInputs = null;
      _forYouNames = const [];
      return (pluginsAndTools: const [], skills: const []);
    }
    final allPlugins = buildPluginItems(applyFilters: false);
    final inputs = (_pluginCatalogEntries, _installedPlugins, _installedSkills);
    if (_forYouInputs != inputs) {
      final scored = ng_rank.scoreForYouCatalogue(
        catalogue: [for (final p in allPlugins) p.toDiscoverItem()],
        installedPlugins: [
          for (final p in _installedPlugins)
            ng_discover.InstalledPluginInfo(
              name: p.name,
              key: p.key,
              status: p.status,
              description: p.description,
              source: p.source,
              catalogName: p.catalogName,
            ),
        ],
        installedSkills: [
          for (final s in _installedSkills)
            ng_discover.InstalledSkillInfo(name: s.name),
        ],
        limit: 16,
      );
      // Only rank IDs are retained. Current overlays/filters are applied below,
      // so cached ranking never lends stale installed/setup/action authority.
      _forYouNames = List.unmodifiable(scored.map((item) => item.name));
      _forYouInputs = inputs;
    }
    final byName = {for (final p in allPlugins) p.name: p};
    final pluginsAndTools = [
      for (final name in _forYouNames)
        if (byName[name] != null &&
            _matchesPluginViewFilters(
              byName[name]!,
              toolsOnly: _kindFilter == DiscoverKindFilter.tools,
            ))
          byName[name]!,
    ];
    final installedNames = {
      for (final s in _installedSkills) s.name.toLowerCase(),
    };
    final skills = _noticeAccepted
        ? [
            for (final item in forYouSkillsState.items)
              if (!installedNames.contains(item.name.toLowerCase()))
                _skillFromDiscoverItem(item),
          ].where(_matchesSkillViewFilters).toList(growable: false)
        : const <DiscoverSkillItem>[];
    return (pluginsAndTools: pluginsAndTools, skills: skills);
  }

  List<DiscoverSkillItem> get combinedExternalSkillSearchResults {
    final trimmed = _query.trim();
    if (trimmed.isEmpty || !_noticeAccepted) return const [];
    final browseHits = ng_rank.filterDiscoverItemsLocally(
      browseShState.items,
      trimmed,
    );
    final clawHits = [
      for (final s in _remoteExternalSkillResults) s.toDiscoverItem(),
    ];
    final merged = ng_rank.mergeSkillSearchResults(
      clawhubResults: clawHits,
      browseShResults: browseHits,
    );
    return [
      for (final item in merged) _skillFromDiscoverItem(item),
    ].where(_matchesSkillViewFilters).toList(growable: false);
  }

  List<DiscoverPluginItem> buildPluginItems({bool applyFilters = true}) {
    final merged = _mergedPluginItems ??= _mergePluginItems();
    if (!applyFilters) return merged;
    final toolsOnly = _kindFilter == DiscoverKindFilter.tools;
    return merged
        .where((item) => _matchesPluginViewFilters(item, toolsOnly: toolsOnly))
        .toList();
  }

  List<DiscoverPluginItem> _mergePluginItems() {
    final byCatalogName = <String, PluginRecord>{};
    final byName = <String, PluginRecord>{};
    for (final rec in _installedPlugins) {
      if (rec.catalogName != null && rec.catalogName!.isNotEmpty) {
        byCatalogName[rec.catalogName!] = rec;
      }
      byName[rec.name] = rec;
      if (rec.key.isNotEmpty) byName[rec.key] = rec;
    }

    final checkUpdates = <String, bool>{
      for (final row in _pluginCheckRows)
        if (row.updateAvailable == true) row.name: true,
    };

    final merged = <DiscoverPluginItem>[];
    final matchedInstalled = <PluginRecord>{};

    for (final entry in _pluginCatalogEntries) {
      final rec = byCatalogName[entry.name] ?? byName[entry.name];
      if (rec != null) matchedInstalled.add(rec);
      final restartPending =
          (rec != null &&
              (_pendingRestartKeys.contains(rec.key) ||
                  _pendingRestartKeys.contains(rec.name))) ||
          _pendingRestartKeys.contains(entry.name);
      final disabledStillRunning =
          (rec != null &&
              !rec.enabled &&
              (_disabledPendingRestartKeys.contains(rec.key) ||
                  _disabledPendingRestartKeys.contains(rec.name))) ||
          _disabledPendingRestartKeys.contains(entry.name);
      final note =
          _postInstallNotes['plugin:${entry.name}'] ??
          (rec != null ? _postInstallNotes['plugin:${rec.name}'] : null);
      merged.add(
        DiscoverPluginItem(
          name: entry.name,
          title: entry.title,
          description: entry.description,
          tier: entry.tier,
          category: entry.category,
          repo: entry.repo,
          sha: entry.sha,
          subdir: entry.subdir,
          maintainer: entry.maintainer,
          version: rec?.version.isNotEmpty == true
              ? rec!.version
              : entry.version,
          requiresHermes: entry.requiresHermes,
          docsUrl: entry.docsUrl,
          platforms: entry.platforms,
          providesTools: entry.providesTools,
          providesHooks: entry.providesHooks,
          providesMiddleware: entry.providesMiddleware,
          requiresEnv: entry.requiresEnv,
          knownIssues: entry.knownIssues,
          installedRecord: rec,
          // When fresh plugins.manage list succeeded, it is authoritative for
          // the selected profile; fall back to catalog flag only if list has
          // not loaded.
          catalogReportedInstalled:
              _pluginsInstalledStatus == DiscoverLoadStatus.ready ||
                  _pluginsInstalledStatus == DiscoverLoadStatus.empty
              ? false
              : entry.installed,
          installedSha: rec?.installedSha ?? entry.installedSha,
          catalogUpdateAvailable:
              entry.updateAvailable || (checkUpdates[entry.name] ?? false),
          restartRequired: restartPending,
          disabledStillRunning: disabledStillRunning,
          postInstallNote: note,
          installState: _matchingPluginRecord(
            'plugin:${entry.name}',
            entry.name,
            entry.installIdentifier,
          ),
          imageUrl: entry.imageUrl,
          screenshots: entry.screenshots,
          videoUrls: entry.videoUrls,
          tags: entry.tags,
          topicCategories:
              entry.topicCategories ??
              ng_cat.classifyDiscoverCategories(
                rawCategories: [if (entry.category.isNotEmpty) entry.category],
                tags: entry.tags,
                title: entry.displayName,
                description: entry.description,
                tools: entry.providesTools,
                directory: ng_discover.DiscoverDirectory.hermesCatalogue,
              ),
          isNewSinceLastVisit: _newSinceLastVisitNames.contains(entry.name),
        ),
      );
    }

    for (final rec in _installedPlugins) {
      if (matchedInstalled.contains(rec)) continue;
      final restartPending =
          _pendingRestartKeys.contains(rec.key) ||
          _pendingRestartKeys.contains(rec.name);
      final disabledStillRunning =
          !rec.enabled &&
          (_disabledPendingRestartKeys.contains(rec.key) ||
              _disabledPendingRestartKeys.contains(rec.name));
      merged.add(
        DiscoverPluginItem(
          name: rec.name,
          title: rec.name,
          description: rec.description,
          tier: rec.catalogTier ?? rec.source,
          category: 'general',
          version: rec.version,
          sha: rec.pinnedSha ?? rec.installedSha ?? '',
          providesTools: rec.tools,
          installedRecord: rec,
          installedSha: rec.installedSha ?? rec.pinnedSha,
          catalogUpdateAvailable: checkUpdates[rec.name] ?? false,
          restartRequired: restartPending,
          disabledStillRunning: disabledStillRunning,
          postInstallNote: _postInstallNotes['plugin:${rec.name}'],
          installState: _matchingPluginRecord(
            'plugin:${rec.name}',
            rec.name,
            '',
          ),
        ),
      );
    }

    return List.unmodifiable(merged);
  }

  void _reconcileSkillUncertainStates() {
    if (_installRecords.isEmpty) return;
    final installedNames = {for (final s in _installedSkills) s.name};
    final installedIds = {...?_sourcesCatalog?.installedIdentifiers};
    final toRemove = <String>[];
    for (final entry in _installRecords.entries) {
      final rec = entry.value;
      if (rec.kind != 'skill') continue;
      final matched =
          installedNames.contains(rec.itemName) ||
          (rec.identifier.isNotEmpty &&
              installedIds.contains(rec.identifier)) ||
          _officialSkills.any(
            (s) =>
                (s.identifier == rec.identifier || s.name == rec.itemName) &&
                (s.installed || installedNames.contains(s.name)),
          );
      if (matched) {
        toRemove.add(entry.key);
      }
    }
    if (toRemove.isEmpty) return;
    final ownerKey = _owner.durableOwnerKey;
    for (final keyId in toRemove) {
      _actionPollTimers.remove(keyId)?.cancel();
      _installRecords.remove(keyId);
      _syncClearedInstallFeedback(keyId);
      unawaited(_installRegistry.remove(ownerKey, keyId).catchError((_) {}));
    }
  }

  void _reconcilePluginUncertainStates() {
    if (_installRecords.isEmpty) return;
    final installedNames = <String>{
      for (final p in _installedPlugins) ...[
        p.name,
        if (p.key.isNotEmpty) p.key,
        if (p.catalogName != null) p.catalogName!,
      ],
    };
    final toRemove = <String>[];
    for (final entry in _installRecords.entries) {
      final rec = entry.value;
      if (rec.kind != 'plugin') continue;
      final matched =
          installedNames.contains(rec.itemName) ||
          (rec.catalogName != null && installedNames.contains(rec.catalogName));
      if (matched) {
        toRemove.add(entry.key);
      }
    }
    if (toRemove.isEmpty) return;
    final ownerKey = _owner.durableOwnerKey;
    for (final keyId in toRemove) {
      _installRecords.remove(keyId);
      _syncClearedInstallFeedback(keyId);
      unawaited(_installRegistry.remove(ownerKey, keyId).catchError((_) {}));
    }
  }

  static DiscoverLoadStatus _classifyError(Object error) {
    if (error is CapabilityException) {
      if (error.permissionDenied) return DiscoverLoadStatus.permissionDenied;
      if (error.notSupported || error.pluginActionUnsupported) {
        return DiscoverLoadStatus.unsupported;
      }
    }
    return DiscoverLoadStatus.error;
  }

  static bool _isOutcomeUnknown(Object error) {
    if (error is CapabilityException && error.outcomeUnknown) return true;
    return error is TimeoutException ||
        error is SocketException ||
        error is HttpException ||
        error is WebSocketException ||
        error is http.ClientException;
  }

  static String _errorText(Object error) {
    if (error is CapabilityException) return error.message;
    return redactLogText('$error');
  }
}
