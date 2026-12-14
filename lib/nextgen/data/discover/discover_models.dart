// Domain models and URL safety helpers for Discover.
import 'package:flutter/foundation.dart';

/// Loading/error state for an independent directory section.
@immutable
class DiscoverSectionState {
  const DiscoverSectionState({
    this.items = const [],
    this.loading = false,
    this.error,
    this.isStale = false,
  });

  final List<DiscoverItem> items;
  final bool loading;
  final String? error;
  final bool isStale;

  DiscoverSectionState copyWith({
    List<DiscoverItem>? items,
    bool? loading,
    String? error,
    bool clearError = false,
    bool? isStale,
  }) => DiscoverSectionState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
    isStale: isStale ?? this.isStale,
  );
}

/// The three kinds of extensions shown in Discover.
enum DiscoverKind { plugin, tool, skill }

/// The public or gateway-backed directory an entry came from.
enum DiscoverDirectory { hermesCatalogue, clawhub, browseSh, hermesHub }

/// Provenance / review tier reported by the directory.
enum DiscoverTier { official, verified, community, unknown }

/// Browse and filter category chips (in display order).
enum DiscoverCategory {
  browser,
  writing,
  design,
  coding,
  research,
  data,
  productivity,
  media,
  voice,
  memory,
  automation,
  models,
  messaging,
  desktop,
}

/// Optional popularity counters supplied by a directory.
@immutable
class DiscoverStats {
  const DiscoverStats({this.downloads, this.installs, this.stars});

  final int? downloads;
  final int? installs;
  final int? stars;

  bool get isEmpty => downloads == null && installs == null && stars == null;

  /// Primary metric for sorting and card summary.
  int get primaryCount => downloads ?? installs ?? stars ?? 0;

  @override
  bool operator ==(Object other) =>
      other is DiscoverStats &&
      other.downloads == downloads &&
      other.installs == installs &&
      other.stars == stars;

  @override
  int get hashCode => Object.hash(downloads, installs, stars);
}

/// Capability and trap disclosure declared by an entry.
@immutable
class DiscoverCapabilities {
  const DiscoverCapabilities({
    this.providesTools = const [],
    this.providesHooks = const [],
    this.providesMiddleware = const [],
    this.requiresEnv = const [],
    this.knownIssues = const [],
  });

  final List<String> providesTools;
  final List<String> providesHooks;
  final List<String> providesMiddleware;
  final List<String> requiresEnv;
  final List<String> knownIssues;

  bool get isEmpty =>
      providesTools.isEmpty &&
      providesHooks.isEmpty &&
      providesMiddleware.isEmpty &&
      requiresEnv.isEmpty &&
      knownIssues.isEmpty;
}

/// How the connected Hermes installs a [DiscoverItem].
@immutable
sealed class DiscoverInstallRequest {
  const DiscoverInstallRequest();

  /// Canonical key used for de-duplication and installed-state matching.
  String get canonicalKey;
}

/// Installs an entry from Hermes's curated plugin catalogue by name.
@immutable
final class DiscoverPluginInstallRequest extends DiscoverInstallRequest {
  const DiscoverPluginInstallRequest(this.catalogName);

  final String catalogName;

  @override
  String get canonicalKey => 'plugin:${catalogName.toLowerCase()}';

  @override
  bool operator ==(Object other) =>
      other is DiscoverPluginInstallRequest && other.catalogName == catalogName;

  @override
  int get hashCode => catalogName.hashCode;
}

/// Installs a skill via Hermes `skills.manage` (`action: 'install'`).
@immutable
final class DiscoverSkillInstallRequest extends DiscoverInstallRequest {
  const DiscoverSkillInstallRequest(this.identifier);

  final String identifier;

  @override
  String get canonicalKey => 'skill:${identifier.toLowerCase()}';

  @override
  bool operator ==(Object other) =>
      other is DiscoverSkillInstallRequest && other.identifier == identifier;

  @override
  int get hashCode => identifier.hashCode;
}

/// One normalised plugin, tool or skill shown in Discover.
@immutable
class DiscoverItem {
  const DiscoverItem({
    required this.id,
    required this.name,
    required this.title,
    required this.summary,
    required this.description,
    required this.kind,
    required this.directory,
    required this.tier,
    required this.installRequest,
    this.categories = const {},
    this.rawCategories = const [],
    this.tags = const [],
    this.imageUrl,
    this.screenshots = const [],
    this.videoUrls = const [],
    this.docsUrl,
    this.maintainer,
    this.version,
    this.stats,
    this.createdAt,
    this.capabilities = const DiscoverCapabilities(),
    this.repo = '',
    this.subdir = '',
    this.sha = '',
    this.platforms = const [],
    this.requiresHermes = '',
    this.installedSha,
    this.updateAvailable = false,
    this.runtimeStatus,
    this.isFeatured = false,
  });

  final String id;
  final String name;
  final String title;
  final String summary;
  final String description;
  final DiscoverKind kind;
  final DiscoverDirectory directory;
  final DiscoverTier tier;
  final DiscoverInstallRequest installRequest;
  final Set<DiscoverCategory> categories;
  final List<String> rawCategories;
  final List<String> tags;
  final String? imageUrl;
  final List<String> screenshots;
  final List<String> videoUrls;
  final String? docsUrl;
  final String? maintainer;
  final String? version;
  final DiscoverStats? stats;
  final DateTime? createdAt;
  final DiscoverCapabilities capabilities;
  final String repo;
  final String subdir;
  final String sha;
  final List<String> platforms;
  final String requiresHermes;
  final String? installedSha;
  final bool updateAvailable;
  final String? runtimeStatus;
  final bool isFeatured;

  /// First raster image to show on cards or detail hero.
  String? get heroImageUrl =>
      imageUrl ?? (screenshots.isNotEmpty ? screenshots.first : null);

  /// Whether any streamable video URL is attached to this entry.
  bool get hasDemoVideo => videoUrls.isNotEmpty;

  DiscoverItem copyWith({
    String? title,
    String? summary,
    String? description,
    DiscoverTier? tier,
    Set<DiscoverCategory>? categories,
    List<String>? tags,
    String? imageUrl,
    List<String>? screenshots,
    List<String>? videoUrls,
    String? docsUrl,
    String? maintainer,
    String? version,
    DiscoverStats? stats,
    DateTime? createdAt,
    DiscoverCapabilities? capabilities,
    String? repo,
    String? subdir,
    String? sha,
    List<String>? platforms,
    String? requiresHermes,
    String? installedSha,
    bool? updateAvailable,
    String? runtimeStatus,
    bool? isFeatured,
  }) {
    return DiscoverItem(
      id: id,
      name: name,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      description: description ?? this.description,
      kind: kind,
      directory: directory,
      tier: tier ?? this.tier,
      installRequest: installRequest,
      categories: categories ?? this.categories,
      rawCategories: rawCategories,
      tags: tags ?? this.tags,
      imageUrl: imageUrl ?? this.imageUrl,
      screenshots: screenshots ?? this.screenshots,
      videoUrls: videoUrls ?? this.videoUrls,
      docsUrl: docsUrl ?? this.docsUrl,
      maintainer: maintainer ?? this.maintainer,
      version: version ?? this.version,
      stats: stats ?? this.stats,
      createdAt: createdAt ?? this.createdAt,
      capabilities: capabilities ?? this.capabilities,
      repo: repo ?? this.repo,
      subdir: subdir ?? this.subdir,
      sha: sha ?? this.sha,
      platforms: platforms ?? this.platforms,
      requiresHermes: requiresHermes ?? this.requiresHermes,
      installedSha: installedSha ?? this.installedSha,
      updateAvailable: updateAvailable ?? this.updateAvailable,
      runtimeStatus: runtimeStatus ?? this.runtimeStatus,
      isFeatured: isFeatured ?? this.isFeatured,
    );
  }
}

/// Summary of an installed plugin reported by `plugins.manage` `list`.
@immutable
class InstalledPluginInfo {
  const InstalledPluginInfo({
    required this.name,
    required this.key,
    required this.status,
    this.description = '',
    this.source = '',
    this.catalogName,
  });

  final String name;
  final String key;
  final String status;
  final String description;
  final String source;
  final String? catalogName;

  bool get isEnabled => status == 'enabled' || status == 'active';
}

/// Summary of an installed skill reported by `skills.manage` `list`.
@immutable
class InstalledSkillInfo {
  const InstalledSkillInfo({required this.name, this.category = ''});

  final String name;
  final String category;
}

/// Detailed skill metadata returned by `skills.manage` `inspect`.
@immutable
class DiscoverSkillInspect {
  const DiscoverSkillInspect({
    this.name,
    this.description,
    this.source,
    this.identifier,
    this.tags = const [],
    this.skillMdPreview,
  });

  final String? name;
  final String? description;
  final String? source;
  final String? identifier;
  final List<String> tags;
  final String? skillMdPreview;
}

/// Outcome of an install RPC call.
enum DiscoverInstallStatus { installed, consentRequired, scanBlocked, refused }

/// Structured result returned after attempting an install on the gateway.
@immutable
class DiscoverInstallResult {
  const DiscoverInstallResult({
    required this.status,
    this.message,
    this.lines = const [],
  });

  final DiscoverInstallStatus status;
  final String? message;
  final List<String> lines;

  bool get ok => status == DiscoverInstallStatus.installed;
}

// ── URL validation helpers ───────────────────────────────────────────────────

/// True for a syntactically valid `https://` URL with a non-empty host.
bool isValidHttpsUrl(String? raw) {
  if (raw == null) return false;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return false;
  return uri.scheme.toLowerCase() == 'https' && uri.host.trim().isNotEmpty;
}

/// Path extension (lowercased, without leading dot) for a URL.
String _urlExtension(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null) return '';
  final path = uri.path.toLowerCase();
  final dot = path.lastIndexOf('.');
  if (dot < 0 || dot == path.length - 1) return '';
  final slash = path.lastIndexOf('/');
  if (dot < slash) return '';
  return path.substring(dot + 1);
}

/// True when [raw] points to an SVG resource (never passed to `Image.network`).
bool isSvgUrl(String raw) => _urlExtension(raw) == 'svg';

/// True when [raw] is an HTTPS streamable demo video (`.mp4`, `.webm`, `.mov`).
bool isStreamableVideoUrl(String? raw) {
  if (!isValidHttpsUrl(raw)) return false;
  final ext = _urlExtension(raw!);
  return ext == 'mp4' || ext == 'webm' || ext == 'mov';
}

/// True when [raw] is an HTTPS YouTube watch/short link (opened externally).
bool isYouTubeUrl(String? raw) {
  if (!isValidHttpsUrl(raw)) return false;
  final host = Uri.parse(raw!.trim()).host.toLowerCase();
  return host == 'youtu.be' ||
      host == 'youtube.com' ||
      host.endsWith('.youtube.com');
}

/// True when [raw] is a safe HTTPS raster image URL (skips `.svg` and videos).
bool isSafeRasterImageUrl(String? raw) {
  if (!isValidHttpsUrl(raw)) return false;
  final trimmed = raw!.trim();
  if (isSvgUrl(trimmed) || isStreamableVideoUrl(trimmed)) return false;
  return true;
}

/// Splits raw media URLs into safe raster screenshots and streamable videos.
({List<String> screenshots, List<String> videos}) partitionMediaUrls(
  Iterable<String> rawUrls,
) {
  final screenshots = <String>[];
  final videos = <String>[];
  final seenImages = <String>{};
  final seenVideos = <String>{};
  for (final raw in rawUrls) {
    final trimmed = raw.trim();
    if (!isValidHttpsUrl(trimmed)) continue;
    if (isStreamableVideoUrl(trimmed)) {
      if (seenVideos.add(trimmed)) videos.add(trimmed);
    } else if (isSafeRasterImageUrl(trimmed)) {
      if (seenImages.add(trimmed)) screenshots.add(trimmed);
    }
  }
  return (screenshots: screenshots, videos: videos);
}

/// Formats a compact human title from a slug/identifier when no explicit title exists.
String humaniseDiscoverName(String name) {
  final clean = name.trim();
  if (clean.isEmpty) return clean;
  final lastSegment = clean.contains('/') ? clean.split('/').last : clean;
  final words = lastSegment
      .split(RegExp(r'[-_]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return clean;
  return words
      .map(
        (w) => w.length == 1
            ? w.toUpperCase()
            : '${w[0].toUpperCase()}${w.substring(1)}',
      )
      .join(' ');
}
