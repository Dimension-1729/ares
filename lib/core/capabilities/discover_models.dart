import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart';

import '../../nextgen/data/discover/discover_categories.dart' as ng_cat;
import '../../nextgen/data/discover/discover_models.dart' as ng_discover;
import '../services/connection_manager.dart';
import '../services/connection_mutation_barrier.dart';
import '../services/desktop_gateway_client.dart';
import '../services/gateway_headers.dart';
import '../services/hermes_sign_in.dart';
import 'discover_operation_models.dart';
export 'discover_operation_models.dart';

import 'capability_admin.dart';

export '../../nextgen/data/discover/discover_models.dart'
    show
        DiscoverCapabilities,
        DiscoverDirectory,
        DiscoverItem,
        DiscoverKind,
        DiscoverStats,
        DiscoverTier,
        humaniseDiscoverName,
        isSafeRasterImageUrl,
        isStreamableVideoUrl,
        isSvgUrl,
        isValidHttpsUrl,
        isYouTubeUrl,
        partitionMediaUrls;

/// The 14 deterministic topic category chips from Discover.
typedef DiscoverTopicCategory = ng_discover.DiscoverCategory;

/// Top-level kind selector shown in Discover (`All`, `Plugins`, `Tools`, `Skills`).
enum DiscoverKindFilter { all, plugins, tools, skills }

/// Top-level catalogue category shown in Discover (retained for tab callers).
enum DiscoverCategory { skills, plugins }

/// Filter for narrowing Discover entries by server installation state.
enum DiscoverFilterMode { all, available, installed }

/// Distinct load outcomes so UI never conflates empty vs error vs unsupported
/// vs permission denied.
enum DiscoverLoadStatus {
  loading,
  ready,
  empty,
  error,
  unsupported,
  permissionDenied,
}

/// Where the plugin discovery catalogue came from.
enum DiscoverPluginCatalogSource { none, gateway, desktopPublicFeed }

/// Authoritative owner/account/profile/epoch snapshot for Discover requests.
///
/// Any change in gateway instance, connection id, base URL, profile, auth/header
/// fingerprint, or [ConnectionMutationBarrier] epoch invalidates in-flight
/// callbacks and closes pending detail/confirmation UI.
@immutable
class DiscoverOwnerSnapshot {
  const DiscoverOwnerSnapshot({
    required this.connectionId,
    required this.label,
    required this.baseUrl,
    required this.profile,
    required this.authFingerprint,
    required this.gatewayIdentity,
    required this.barrierEpoch,
  });

  factory DiscoverOwnerSnapshot.fromConnection(
    SavedConnection connection, {
    Object? gatewayIdentity,
    String? profileOverride,
  }) {
    final profile = (profileOverride ?? connection.gatewayProfile)?.trim();
    final resolvedBaseUrl = DesktopGatewayClient.normalizedGatewayBaseUrl(
      connection,
    );
    return DiscoverOwnerSnapshot(
      connectionId: connection.id,
      label: connection.label.trim().isEmpty
          ? connection.host
          : connection.label.trim(),
      baseUrl: resolvedBaseUrl.isNotEmpty
          ? resolvedBaseUrl
          : connection.baseUrl,
      profile: (profile == null || profile.isEmpty) ? null : profile,
      authFingerprint: _authFingerprint(
        connection,
        resolvedOrigin: resolvedBaseUrl.isNotEmpty
            ? resolvedBaseUrl
            : connection.baseUrl,
      ),
      gatewayIdentity: gatewayIdentity,
      barrierEpoch: ConnectionMutationBarrier.capture(connection.id),
    );
  }

  factory DiscoverOwnerSnapshot.fallback({
    String? profile,
    Object? gatewayIdentity,
  }) {
    final cleanProfile = profile?.trim();
    return DiscoverOwnerSnapshot(
      connectionId: 'local-admin',
      label: 'Gateway',
      baseUrl: '',
      profile: (cleanProfile == null || cleanProfile.isEmpty)
          ? null
          : cleanProfile,
      authFingerprint: '',
      gatewayIdentity: gatewayIdentity,
      barrierEpoch: ConnectionMutationBarrier.capture('local-admin'),
    );
  }

  final String connectionId;
  final String label;
  final String baseUrl;
  final String? profile;
  final String authFingerprint;
  final Object? gatewayIdentity;
  final Object? barrierEpoch;

  String get targetLabel {
    final p = profile?.trim();
    return (p != null && p.isNotEmpty) ? '$label · $p' : label;
  }

  /// Deterministic, collision-resistant owner namespace key for durable local
  /// install state across connection ID, origin, profile, credentials,
  /// effective custom/vault headers, and mTLS certificate identity.
  String get durableOwnerKey => sha256
      .convert(
        utf8.encode(
          jsonEncode([connectionId, baseUrl, profile ?? '', authFingerprint]),
        ),
      )
      .toString();

  bool sameTargetAs(DiscoverOwnerSnapshot other) =>
      connectionId == other.connectionId &&
      baseUrl == other.baseUrl &&
      profile == other.profile &&
      authFingerprint == other.authFingerprint &&
      identical(gatewayIdentity, other.gatewayIdentity);

  bool isBarrierCurrent() {
    if (barrierEpoch == null &&
        !ConnectionMutationBarrier.isPending(connectionId)) {
      return ConnectionMutationBarrier.capture(connectionId) == null;
    }
    return ConnectionMutationBarrier.isCurrent(connectionId, barrierEpoch);
  }

  static String _authFingerprint(
    SavedConnection c, {
    required String resolvedOrigin,
  }) {
    final effectiveHeaders = <String, String>{};
    for (final entry in normalizeRemoteHeaders(c.customHeaders).entries) {
      effectiveHeaders[entry.key.toLowerCase()] = entry.value;
    }
    final vault = HermesSignInVault.instance;
    final originUri = Uri.tryParse(resolvedOrigin);
    if (originUri != null && originUri.hasAuthority) {
      for (final entry in vault.accessHeadersFor(originUri).entries) {
        effectiveHeaders[entry.key.toLowerCase()] = entry.value;
      }
    }
    final singleUrl = c.singleLoginUrl;
    final session =
        (singleUrl != null ? vault.sessionFor(singleUrl) : null) ??
        (resolvedOrigin.isNotEmpty ? vault.sessionFor(resolvedOrigin) : null);
    final principal = session == null
        ? null
        : [
            session.provider,
            session.userId ?? '',
            if (session.userId?.isNotEmpty != true) session.accessToken,
          ];
    final sortedHeaders = [
      for (final key in effectiveHeaders.keys.toList()..sort())
        [key, effectiveHeaders[key]!],
    ];
    final mtls = c.clientCertificate;
    final mtlsIdentity = mtls == null
        ? null
        : [
            mtls.label,
            mtls.certificatePemPath,
            mtls.privateKeyPemPath,
            mtls.privateKeyPassword ?? '',
            _fileDigestOrMissing(mtls.certificatePemPath),
            _fileDigestOrMissing(mtls.privateKeyPemPath),
          ];
    return sha256
        .convert(
          utf8.encode(
            jsonEncode([
              c.apiKey,
              c.dashboardUsername ?? '',
              c.dashboardPassword ?? '',
              c.singleLoginUrl ?? '',
              c.singleLogin,
              c.desktopGatewayUrl ?? '',
              c.dashboardPortOverride ?? 0,
              c.dashboardProxied,
              c.signInMethod ?? '',
              c.deploymentToken ?? '',
              c.gatewayPrefix ?? '',
              principal,
              sortedHeaders,
              mtlsIdentity,
            ]),
          ),
        )
        .toString();
  }

  static String _fileDigestOrMissing(String path) {
    if (path.trim().isEmpty) return '';
    try {
      final file = File(path);
      if (!file.existsSync()) return 'missing';
      return sha256.convert(file.readAsBytesSync()).toString();
    } catch (_) {
      return 'unreadable';
    }
  }
}

/// Durable install lifecycle state tracked per-owner in local persistence so
/// acknowledged async spawns and lost-reply mutations cannot be duplicated
/// across refreshes or route close/reopen.
enum DiscoverInstallStatus {
  pendingDispatch,
  spawned,
  outcomeUnknown,
  failed,
  completed,
  needsSetup,
  restartRequired,
}

/// Durable install record for a skill or plugin bound to a specific owner.
@immutable
class DiscoverInstallRecord {
  const DiscoverInstallRecord({
    required this.keyId,
    required this.kind,
    required this.itemName,
    required this.identifier,
    required this.status,
    this.catalogName,
    this.actionName,
    this.pid,
    this.errorMessage,
    this.operation,
    this.updatedAtMs = 0,
  });

  factory DiscoverInstallRecord.fromJson(Map<String, dynamic> json) {
    final statusName = '${json['status'] ?? ''}';
    final status = DiscoverInstallStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => DiscoverInstallStatus.outcomeUnknown,
    );
    final rawPid = json['pid'];
    return DiscoverInstallRecord(
      keyId: '${json['keyId'] ?? ''}',
      kind: '${json['kind'] ?? ''}',
      itemName: '${json['itemName'] ?? ''}',
      identifier: '${json['identifier'] ?? ''}',
      status: status,
      catalogName: json['catalogName'] as String?,
      actionName: json['actionName'] as String?,
      pid: rawPid is num ? rawPid.toInt() : null,
      errorMessage: json['errorMessage'] as String?,
      operation: json['operation'] is Map
          ? DiscoverOperation.fromJson(
              Map<String, dynamic>.from(json['operation'] as Map),
            )
          : null,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  final String keyId;
  final String kind;
  final String itemName;
  final String identifier;
  final DiscoverInstallStatus status;
  final String? catalogName;
  final String? actionName;
  final int? pid;
  final String? errorMessage;
  final DiscoverOperation? operation;
  final int updatedAtMs;

  bool get blocksNewInstall =>
      status == DiscoverInstallStatus.pendingDispatch ||
      status == DiscoverInstallStatus.spawned ||
      status == DiscoverInstallStatus.outcomeUnknown;

  Map<String, dynamic> toJson() => {
    'keyId': keyId,
    'kind': kind,
    'itemName': itemName,
    'identifier': identifier,
    'status': status.name,
    if (catalogName != null) 'catalogName': catalogName,
    if (actionName != null) 'actionName': actionName,
    if (pid != null) 'pid': pid,
    if (errorMessage != null) 'errorMessage': errorMessage,
    if (operation != null) 'operation': operation!.toJson(),
    'updatedAtMs': updatedAtMs,
  };
}

/// Immutable confirmed plugin source tuple binding exact `repo#subdir` and
/// 40-char commit SHA so catalogue drift before or during dispatch is refused.
@immutable
class DiscoverConfirmedPluginSource {
  const DiscoverConfirmedPluginSource({
    required this.catalogName,
    required this.repo,
    required this.subdir,
    required this.identifier,
    required this.sha,
  });

  final String catalogName;
  final String repo;
  final String subdir;
  final String identifier;
  final String sha;

  static String normalizeRepo(String raw) {
    var value = raw.trim().toLowerCase();
    value = value.replaceAll(RegExp(r'^https?://'), '');
    value = value.replaceAll(RegExp(r'^ssh://'), '');
    value = value.replaceAll(RegExp(r'^git@'), '');
    value = value.replaceFirst(':', '/');
    value = value.replaceAll(RegExp(r'\.git$'), '');
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  static String normalizeSubdir(String raw) =>
      raw.trim().replaceAll('\\', '/').replaceAll(RegExp(r'^/+|/+$'), '');

  bool matchesCatalogEntry(PluginCatalogEntry entry) {
    if (entry.name.trim() != catalogName.trim()) return false;
    if (normalizeRepo(entry.repo) != normalizeRepo(repo)) return false;
    if (normalizeSubdir(entry.subdir) != normalizeSubdir(subdir)) return false;
    final entrySha = entry.sha.trim().toLowerCase();
    if (entrySha.isNotEmpty && entrySha != sha.trim().toLowerCase()) {
      return false;
    }
    return true;
  }
}

/// Post-install/activation summary returned by the gateway so the UI reports
/// installed vs enabled vs setup-needed vs restart-required honestly.
class DiscoverPostInstallNote {
  const DiscoverPostInstallNote({
    required this.itemName,
    required this.enabled,
    this.restartRequired = false,
    this.gatewayReloaded = false,
    this.missingEnv = const [],
    this.knownIssues = const [],
    this.warnings = const [],
    this.missingDependencies = const [],
    this.liveSkills = const [],
    this.liveMcpServers = const [],
    this.deferredKinds = const [],
    this.loadError,
  });

  final String itemName;
  final bool enabled;
  final bool restartRequired;
  final bool gatewayReloaded;
  final List<String> missingEnv;
  final List<String> knownIssues;
  final List<String> warnings;
  final List<String> missingDependencies;
  final List<String> liveSkills;
  final List<String> liveMcpServers;
  final List<String> deferredKinds;
  final String? loadError;

  bool get needsSetup =>
      missingEnv.isNotEmpty ||
      knownIssues.isNotEmpty ||
      missingDependencies.isNotEmpty ||
      (loadError?.isNotEmpty ?? false);
}

/// Unified view item for a Discover skill row (hub entry, ClawHub, browse.sh,
/// and/or installed skill).
class DiscoverSkillItem {
  const DiscoverSkillItem({
    required this.name,
    required this.description,
    required this.source,
    required this.identifier,
    required this.trustLevel,
    this.category,
    this.repo,
    this.tags = const [],
    this.installedRecord,
    this.installedByHubId = false,
    this.updateAvailable = false,
    this.isFeatured = false,
    this.installState,
    this.title = '',
    this.summary = '',
    this.docsUrl,
    this.maintainer,
    this.version,
    this.stats,
    this.createdAt,
    this.imageUrl,
    this.screenshots = const [],
    this.videoUrls = const [],
    this.topicCategories,
    this.directory = ng_discover.DiscoverDirectory.hermesHub,
    this.tier,
  });

  final String name;
  final String description;
  final String source;
  final String identifier;
  final String trustLevel;
  final String? category;
  final String? repo;
  final List<String> tags;
  final SkillRecord? installedRecord;
  final bool installedByHubId;
  final bool updateAvailable;
  final bool isFeatured;
  final DiscoverInstallRecord? installState;
  final String title;
  final String summary;
  final String? docsUrl;
  final String? maintainer;
  final String? version;
  final ng_discover.DiscoverStats? stats;
  final DateTime? createdAt;
  final String? imageUrl;
  final List<String> screenshots;
  final List<String> videoUrls;
  // null means not classified; an empty set is a valid prepared result.
  final Set<DiscoverTopicCategory>? topicCategories;
  final ng_discover.DiscoverDirectory directory;
  final ng_discover.DiscoverTier? tier;

  String get displayName => title.trim().isNotEmpty ? title.trim() : name;
  String? get heroImageUrl =>
      imageUrl ?? (screenshots.isNotEmpty ? screenshots.first : null);
  bool get hasDemoVideo => videoUrls.isNotEmpty;
  bool get installed => installedRecord != null || installedByHubId;
  bool get enabled => installedRecord?.enabled ?? false;
  bool get locked => installedRecord?.locked ?? false;
  bool get editable => installedRecord?.editable ?? false;
  bool get hubUninstallable => installedRecord?.provenance == 'hub';
  String get keyId =>
      identifier.isNotEmpty ? 'skill:$identifier' : 'skill:$name';

  ng_discover.DiscoverTier get discoverTier {
    if (tier != null) return tier!;
    final t = trustLevel.toLowerCase();
    final s = source.toLowerCase();
    if (s == 'official' || t == 'builtin' || t == 'official') {
      return ng_discover.DiscoverTier.official;
    }
    if (t == 'trusted' || t == 'verified') {
      return ng_discover.DiscoverTier.verified;
    }
    if (t == 'community' || s == 'clawhub' || s == 'browse-sh') {
      return ng_discover.DiscoverTier.community;
    }
    return ng_discover.DiscoverTier.unknown;
  }

  Set<DiscoverTopicCategory> get effectiveTopicCategories =>
      topicCategories ??
      ng_cat.classifyDiscoverCategories(
        rawCategories: [
          if (category != null && category!.isNotEmpty) category!,
          if (source.isNotEmpty) source,
        ],
        tags: tags,
        title: displayName,
        summary: summary,
        description: description,
        directory: directory,
      );

  ng_discover.DiscoverItem toDiscoverItem() => ng_discover.DiscoverItem(
    id: keyId,
    name: name,
    title: displayName,
    summary: summary.isNotEmpty ? summary : description,
    description: description,
    kind: ng_discover.DiscoverKind.skill,
    directory: directory,
    tier: discoverTier,
    installRequest: ng_discover.DiscoverSkillInstallRequest(
      identifier.isNotEmpty ? identifier : name,
    ),
    categories: effectiveTopicCategories,
    rawCategories: [if (category != null && category!.isNotEmpty) category!],
    tags: tags,
    imageUrl: imageUrl,
    screenshots: screenshots,
    videoUrls: videoUrls,
    docsUrl: docsUrl,
    maintainer: maintainer ?? (source.isNotEmpty ? source : null),
    version: version,
    stats: stats,
    createdAt: createdAt,
    repo: repo ?? '',
    isFeatured: isFeatured,
  );
}

/// Unified view item for a Discover plugin or tool row (catalogue entry and/or
/// installed plugin).
class DiscoverPluginItem {
  const DiscoverPluginItem({
    required this.name,
    required this.title,
    required this.description,
    required this.tier,
    required this.category,
    this.repo = '',
    this.sha = '',
    this.subdir = '',
    this.maintainer = '',
    this.version = '',
    this.requiresHermes = '',
    this.docsUrl = '',
    this.platforms = const [],
    this.providesTools = const [],
    this.providesHooks = const [],
    this.providesMiddleware = const [],
    this.requiresEnv = const [],
    this.knownIssues = const [],
    this.installedRecord,
    this.catalogReportedInstalled = false,
    this.installedSha,
    this.catalogUpdateAvailable = false,
    this.restartRequired = false,
    this.disabledStillRunning = false,
    this.postInstallNote,
    this.installState,
    this.imageUrl,
    this.screenshots = const [],
    this.videoUrls = const [],
    this.tags = const [],
    this.topicCategories,
    this.isNewSinceLastVisit = false,
  });

  final String name;
  final String title;
  final String description;
  final String tier;
  final String category;
  final String repo;
  final String sha;
  final String subdir;
  final String maintainer;
  final String version;
  final String requiresHermes;
  final String docsUrl;
  final List<String> platforms;
  final List<String> providesTools;
  final List<String> providesHooks;
  final List<String> providesMiddleware;
  final List<String> requiresEnv;
  final List<String> knownIssues;
  final PluginRecord? installedRecord;
  final bool catalogReportedInstalled;
  final String? installedSha;
  final bool catalogUpdateAvailable;
  final bool restartRequired;
  final bool disabledStillRunning;
  final DiscoverPostInstallNote? postInstallNote;
  final DiscoverInstallRecord? installState;
  final String? imageUrl;
  final List<String> screenshots;
  final List<String> videoUrls;
  final List<String> tags;
  // null means not classified; an empty set is a valid prepared result.
  final Set<DiscoverTopicCategory>? topicCategories;
  final bool isNewSinceLastVisit;

  String get displayName => title.trim().isNotEmpty ? title.trim() : name;
  ng_discover.DiscoverKind get kind =>
      (category.trim().toLowerCase() == 'tools' || providesTools.isNotEmpty)
      ? ng_discover.DiscoverKind.tool
      : ng_discover.DiscoverKind.plugin;
  bool get isTool => kind == ng_discover.DiscoverKind.tool;
  ng_discover.DiscoverTier get discoverTier => switch (tier.toLowerCase()) {
    'official' => ng_discover.DiscoverTier.official,
    'verified' => ng_discover.DiscoverTier.verified,
    'community' => ng_discover.DiscoverTier.community,
    _ => ng_discover.DiscoverTier.unknown,
  };
  String? get heroImageUrl =>
      imageUrl ?? (screenshots.isNotEmpty ? screenshots.first : null);
  bool get hasDemoVideo => videoUrls.isNotEmpty;
  Set<DiscoverTopicCategory> get effectiveTopicCategories =>
      topicCategories ??
      ng_cat.classifyDiscoverCategories(
        rawCategories: [if (category.isNotEmpty) category],
        tags: tags,
        title: displayName,
        description: description,
        tools: providesTools,
        directory: ng_discover.DiscoverDirectory.hermesCatalogue,
      );

  bool get installed => installedRecord != null || catalogReportedInstalled;
  bool get enabled => installedRecord?.enabled ?? false;
  bool get updateAvailable =>
      (installedRecord?.updateAvailable ?? false) || catalogUpdateAvailable;
  bool get removable => installedRecord?.removable ?? false;
  bool get needsSetup =>
      (installedRecord?.missingRequiredSettings.isNotEmpty ?? false) ||
      (installedRecord?.servers.any((s) => s.state != 'connected') ?? false) ||
      (postInstallNote?.missingEnv.isNotEmpty ?? false) ||
      (postInstallNote?.missingDependencies.isNotEmpty ?? false) ||
      (postInstallNote?.loadError?.isNotEmpty ?? false);
  String get installIdentifier => subdir.isNotEmpty ? '$repo#$subdir' : repo;
  String get keyId => 'plugin:$name';

  ng_discover.DiscoverItem toDiscoverItem() => ng_discover.DiscoverItem(
    id: 'catalog:$name',
    name: name,
    title: displayName,
    summary: description,
    description: description,
    kind: kind,
    directory: ng_discover.DiscoverDirectory.hermesCatalogue,
    tier: discoverTier,
    installRequest: ng_discover.DiscoverPluginInstallRequest(name),
    categories: effectiveTopicCategories,
    rawCategories: [if (category.isNotEmpty) category],
    tags: tags,
    imageUrl: imageUrl,
    screenshots: screenshots,
    videoUrls: videoUrls,
    docsUrl: ng_discover.isValidHttpsUrl(docsUrl) ? docsUrl : null,
    maintainer: maintainer.trim().isEmpty ? null : maintainer.trim(),
    version: version.trim().isEmpty ? null : version.trim(),
    capabilities: ng_discover.DiscoverCapabilities(
      providesTools: providesTools,
      providesHooks: providesHooks,
      providesMiddleware: providesMiddleware,
      requiresEnv: requiresEnv,
      knownIssues: knownIssues,
    ),
    repo: repo,
    subdir: subdir,
    sha: sha,
    platforms: platforms,
    requiresHermes: requiresHermes,
    installedSha: installedSha,
    updateAvailable: updateAvailable,
  );
}

/// Result of fetching Desktop's canonical static plugin feed.
typedef DiscoverPublicPluginFeedFetcher = Future<PluginCatalogFeed> Function();

/// Validates a catalog JSON body without gateway auth.
PluginCatalogFeed parseDiscoverPublicPluginsBody(String rawBody) {
  final decoded = jsonDecode(rawBody);
  return CapabilityAdmin.parsePublicPluginsJson(decoded);
}
