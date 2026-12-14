import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:markdown/markdown.dart' as md;

import 'connection_manager.dart';

/// In-memory budget for previews (images, PDFs, video) of chat deliveries
/// and Assets. Larger files go to disk instead; see [maxLargeAttachmentBytes].
const maxAttachmentDownloadBytes = 25 * 1024 * 1024;

/// Save/Share budget for a gateway file streamed to the phone's cache.
/// Stock Hermes' `/api/fs/download` has no size cap, so 1 GiB is ours.
const maxLargeAttachmentBytes = 1024 * 1024 * 1024;

final _kanbanAttachmentIdRe = RegExp(r'^[0-9]{1,18}$');
final _kanbanSlugRe = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');
final _urlControlCharsRe = RegExp(r'[\x00-\x1f\x7f\\]');
final _encodedTraversalRe = RegExp(r'%(?:2e|2f|5c)', caseSensitive: false);
final _bareHttpUrlRe = RegExp(
  r'''https?://[^\s<>"'`)\]}]+''',
  caseSensitive: false,
);
const _urlTrailingPunctuation = '.,;:!?';

int _normalizedUriPort(Uri uri) =>
    uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);

/// A validated same-origin `/api/plugins/kanban/attachments/{id}` reference
/// bound to the owning dashboard's exact origin, port, path prefix, and
/// authorized profile/board query scope.
final class TrustedKanbanAttachmentRef {
  const TrustedKanbanAttachmentRef({
    required this.attachmentId,
    required this.profile,
    required this.canonicalUrl,
    this.board,
    this.label,
  });

  final String attachmentId;
  final String profile;
  final String canonicalUrl;
  final String? board;
  final String? label;

  String get endpoint => 'plugins/kanban/attachments/$attachmentId';

  Map<String, String> get queryParameters => {
    'profile': profile,
    'board': ?board,
  };

  String get dedupeKey => '$attachmentId|${board ?? ''}|$profile';
}

/// Validates [rawUrl] as a same-origin trusted Kanban attachment endpoint on
/// [dashboardBaseUrl]. Fails closed (returns null) for foreign hosts, port or
/// scheme mismatches, embedded credentials, path traversal, unknown query keys,
/// or out-of-scope profile parameters. Never aliases IP/FQDN hosts.
TrustedKanbanAttachmentRef? parseTrustedKanbanAttachmentUrl(
  String rawUrl, {
  required String dashboardBaseUrl,
  String? allowedProfile,
  Set<String> additionalAllowedProfiles = const {},
  String? label,
}) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty ||
      _urlControlCharsRe.hasMatch(trimmed) ||
      _encodedTraversalRe.hasMatch(trimmed)) {
    return null;
  }
  final candidate = Uri.tryParse(trimmed);
  final base = Uri.tryParse(dashboardBaseUrl.trim());
  if (candidate == null ||
      base == null ||
      !candidate.hasScheme ||
      candidate.host.isEmpty ||
      candidate.userInfo.isNotEmpty ||
      candidate.hasFragment ||
      base.host.isEmpty) {
    return null;
  }
  final scheme = candidate.scheme.toLowerCase();
  final baseScheme = base.scheme.toLowerCase();
  if (scheme != baseScheme) return null;
  // A saved LAN dashboard may intentionally use HTTP. Keep its exact origin
  // rather than disabling authenticated cards or downgrading an HTTPS target.
  // This exception is only for the configured dashboard, never foreign URLs.
  if (scheme != 'https' && scheme != 'http') {
    return null;
  }
  if (candidate.host.toLowerCase() != base.host.toLowerCase()) return null;
  if (_normalizedUriPort(candidate) != _normalizedUriPort(base)) return null;

  // Inspect raw path before normalization so `..` / `.` segments are rejected.
  final rawBeforeQuery = trimmed.split('?').first;
  final authorityEnd = rawBeforeQuery.indexOf('://');
  if (authorityEnd < 0) return null;
  final pathStart = rawBeforeQuery.indexOf('/', authorityEnd + 3);
  if (pathStart < 0) return null;
  final rawPath = rawBeforeQuery.substring(pathStart);
  if (rawPath.split('/').any((segment) => segment == '.' || segment == '..')) {
    return null;
  }

  final baseSegments = base.pathSegments.where((s) => s.isNotEmpty).toList();
  final candidateSegments = candidate.pathSegments
      .where((s) => s.isNotEmpty)
      .toList();
  if (candidateSegments.length != baseSegments.length + 5) return null;
  for (var i = 0; i < baseSegments.length; i++) {
    if (candidateSegments[i] != baseSegments[i]) return null;
  }
  final tail = candidateSegments.sublist(baseSegments.length);
  if (tail[0] != 'api' ||
      tail[1] != 'plugins' ||
      tail[2] != 'kanban' ||
      tail[3] != 'attachments') {
    return null;
  }
  final id = tail[4];
  final parsedId = _kanbanAttachmentIdRe.hasMatch(id) ? int.tryParse(id) : null;
  if (parsedId == null || parsedId <= 0) return null;

  String? board;
  String? requestedProfile;
  for (final entry in candidate.queryParametersAll.entries) {
    if (entry.value.length != 1) return null;
    final value = entry.value.single;
    switch (entry.key) {
      case 'board':
        if (!_kanbanSlugRe.hasMatch(value)) return null;
        board = value;
      case 'profile':
        if (value == 'current' || !_kanbanSlugRe.hasMatch(value)) return null;
        requestedProfile = value;
      default:
        // Reject unknown or sensitive query parameters (e.g. token/redirect).
        return null;
    }
  }

  final defaultProfile = (allowedProfile?.trim().isNotEmpty == true)
      ? allowedProfile!.trim()
      : 'default';
  if (defaultProfile == 'current' || !_kanbanSlugRe.hasMatch(defaultProfile)) {
    return null;
  }
  final allowedProfiles = <String>{
    defaultProfile,
    for (final p in additionalAllowedProfiles)
      if (p.trim().isNotEmpty &&
          p.trim() != 'current' &&
          _kanbanSlugRe.hasMatch(p.trim()))
        p.trim(),
  };
  final effectiveProfile = requestedProfile ?? defaultProfile;
  if (!allowedProfiles.contains(effectiveProfile)) return null;

  return TrustedKanbanAttachmentRef(
    attachmentId: id,
    profile: effectiveProfile,
    board: board,
    canonicalUrl: candidate.toString(),
    label: label,
  );
}

/// Extracts same-origin trusted Kanban attachment URLs from prose outside code
/// spans, code blocks, and blockquotes. Deduplicates while preserving order.
List<TrustedKanbanAttachmentRef> extractTrustedKanbanAttachmentUrls(
  String text, {
  required String dashboardBaseUrl,
  String? allowedProfile,
  Set<String> additionalAllowedProfiles = const {},
}) {
  if (!text.contains('/api/plugins/kanban/attachments/')) return const [];
  final found = <String, TrustedKanbanAttachmentRef>{};

  void consider(String raw, {String? label}) {
    var trimmed = raw.trim();
    while (trimmed.isNotEmpty &&
        _urlTrailingPunctuation.contains(trimmed[trimmed.length - 1])) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    final cleanLabel = label?.trim();
    final usefulLabel =
        cleanLabel != null &&
            cleanLabel.isNotEmpty &&
            cleanLabel != trimmed &&
            !cleanLabel.startsWith('http://') &&
            !cleanLabel.startsWith('https://')
        ? cleanLabel
        : null;
    final parsed = parseTrustedKanbanAttachmentUrl(
      trimmed,
      dashboardBaseUrl: dashboardBaseUrl,
      allowedProfile: allowedProfile,
      additionalAllowedProfiles: additionalAllowedProfiles,
      label: usefulLabel,
    );
    if (parsed != null) {
      found.putIfAbsent(parsed.dedupeKey, () => parsed);
    }
  }

  void walk(md.Node node) {
    if (node is md.Element) {
      if (const {'code', 'pre', 'blockquote'}.contains(node.tag)) return;
      if (node.tag == 'a') {
        final href = node.attributes['href'];
        if (href != null) {
          consider(href, label: node.textContent);
        }
        return;
      }
      node.children?.forEach(walk);
      return;
    }
    if (node is md.Text) {
      for (final match in _bareHttpUrlRe.allMatches(node.text)) {
        consider(match.group(0)!);
      }
    }
  }

  try {
    md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
    ).parse(text).forEach(walk);
  } on StackOverflowError {
    return const [];
  }
  return List.unmodifiable(found.values);
}

/// A data source that can write a gateway file straight to disk.
abstract class RemoteFileStreamingSource {
  /// Streams [path] into [target]; returns the server's filename, or null
  /// when this source can't stream that path (e.g. an external URL).
  Future<String?> downloadToFile(
    String path,
    File target, {
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  });
}

class RemoteDirectory {
  final String path;
  final String? branch;

  const RemoteDirectory({required this.path, this.branch});
}

class RemoteFileEntry {
  final String name;
  final String path;
  final bool isDirectory;

  const RemoteFileEntry({
    required this.name,
    required this.path,
    required this.isDirectory,
  });

  factory RemoteFileEntry.fromJson(Map<String, dynamic> json) =>
      RemoteFileEntry(
        name: json['name'] as String? ?? '',
        path: json['path'] as String? ?? '',
        isDirectory: json['isDirectory'] == true,
      );
}

class RemoteTextPreview {
  final String path;
  final String text;
  final String language;
  final String mimeType;
  final int byteSize;
  final bool binary;
  final bool truncated;

  const RemoteTextPreview({
    required this.path,
    required this.text,
    required this.language,
    required this.mimeType,
    required this.byteSize,
    required this.binary,
    required this.truncated,
  });

  factory RemoteTextPreview.fromJson(Map<String, dynamic> json) =>
      RemoteTextPreview(
        path: json['path'] as String? ?? '',
        text: json['text'] as String? ?? '',
        language: json['language'] as String? ?? 'text',
        mimeType: json['mimeType'] as String? ?? 'text/plain',
        byteSize: (json['byteSize'] as num?)?.toInt() ?? 0,
        binary: json['binary'] == true,
        truncated: json['truncated'] == true,
      );
}

class RemoteFileDownload {
  final String filename;
  final Uint8List bytes;

  RemoteFileDownload({required this.filename, required List<int> bytes})
    : bytes = Uint8List.fromList(bytes);
}

abstract class RemoteFilesDataSource {
  Future<RemoteDirectory> defaultDirectory();
  Future<List<RemoteFileEntry>> listDirectory(String path);
  Future<RemoteTextPreview> readText(String path);
  Future<RemoteFileDownload> download(String path);
}

class RemoteFilesClient
    implements RemoteFilesDataSource, RemoteFileStreamingSource {
  final DashboardClient dashboard;
  final String? profile;
  final String? sessionId;
  final int? maxDownloadBytes;
  final bool closeDashboardOnClose;
  final bool Function()? isCurrent;
  final Set<String> allowedKanbanProfiles;
  http.Client? _urlHttpClient;
  bool _closed = false;

  RemoteFilesClient({
    required this.dashboard,
    this.profile,
    this.sessionId,
    this.maxDownloadBytes,
    this.closeDashboardOnClose = true,
    this.isCurrent,
    this.allowedKanbanProfiles = const {},
    this._urlHttpClient,
  });

  factory RemoteFilesClient.fromConnection(
    SavedConnection connection, {
    String? profile,
    String? sessionId,
    http.Client? httpClient,
    http.Client? urlHttpClient,
    int? maxDownloadBytes,
    bool Function()? isCurrent,
    Set<String> allowedKanbanProfiles = const {},
  }) => RemoteFilesClient(
    dashboard: DashboardClient.fromConnection(
      connection,
      httpClient: httpClient,
    ),
    profile: profile ?? connection.gatewayProfile,
    sessionId: sessionId,
    maxDownloadBytes: maxDownloadBytes,
    isCurrent: isCurrent,
    allowedKanbanProfiles: allowedKanbanProfiles,
    urlHttpClient: urlHttpClient,
  );

  void _checkActive() {
    if (_closed || !(isCurrent?.call() ?? true)) {
      throw StateError('Remote files client is closed');
    }
  }

  TrustedKanbanAttachmentRef? _trustedKanban(String path) =>
      parseTrustedKanbanAttachmentUrl(
        path,
        dashboardBaseUrl: dashboard.baseUrl,
        allowedProfile: profile ?? dashboard.gatewayProfile,
        additionalAllowedProfiles: allowedKanbanProfiles,
      );

  Map<String, String> _scopedQuery(
    Map<String, String> parameters, {
    bool includeSession = false,
  }) => {
    ...parameters,
    if (profile?.isNotEmpty == true) 'profile': profile!,
    if (includeSession && sessionId?.isNotEmpty == true)
      'session_id': sessionId!,
  };

  @override
  Future<RemoteDirectory> defaultDirectory() async {
    final data = await dashboard.apiGet(
      'fs/default-cwd',
      queryParameters: _scopedQuery(const {}),
    );
    return RemoteDirectory(
      path: data['cwd'] as String? ?? '/',
      branch: data['branch'] as String?,
    );
  }

  @override
  Future<List<RemoteFileEntry>> listDirectory(String path) async {
    final data = await dashboard.apiGet(
      'fs/list',
      queryParameters: _scopedQuery({'path': path}),
    );
    final error = data['error'] as String?;
    if (error != null && error.isNotEmpty) {
      throw Exception('Could not read directory: $error');
    }
    final entries = (data['entries'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RemoteFileEntry.fromJson)
        .toList();
    entries.sort(
      (left, right) => left.isDirectory == right.isDirectory
          ? left.name.toLowerCase().compareTo(right.name.toLowerCase())
          : left.isDirectory
          ? -1
          : 1,
    );
    return entries;
  }

  @override
  Future<RemoteTextPreview> readText(String path) async {
    final data = await dashboard.apiGet(
      'fs/read-text',
      queryParameters: _scopedQuery({'path': path}),
    );
    return RemoteTextPreview.fromJson(data);
  }

  @override
  Future<RemoteFileDownload> download(String path) =>
      _download(path, maxDownloadBytes);

  /// A browser owns this client; previewing must not close it or inherit an
  /// unbounded Save budget. Enforce the preview limit on the HTTP stream.
  Future<RemoteFileDownload> downloadPreview(String path) => _download(
    path,
    maxDownloadBytes != null && maxDownloadBytes! < maxAttachmentDownloadBytes
        ? maxDownloadBytes
        : maxAttachmentDownloadBytes,
  );

  Future<RemoteFileDownload> _download(String path, int? maxBytes) async {
    _checkActive();
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(path)) {
      final kanban = _trustedKanban(path);
      if (kanban != null) {
        final response = await dashboard.apiGetBytes(
          kanban.endpoint,
          queryParameters: kanban.queryParameters,
          maxBytes: maxBytes,
        );
        _checkActive();
        return RemoteFileDownload(
          filename:
              _dispositionFilename(response.headers) ??
              'attachment-${kanban.attachmentId}',
          bytes: response.bodyBytes,
        );
      }
      return _downloadUrl(Uri.parse(path), maxBytes: maxBytes);
    }
    final response = await dashboard.apiGetBytes(
      'fs/download',
      queryParameters: _scopedQuery({'path': path}, includeSession: true),
      maxBytes: maxBytes,
    );
    _checkActive();
    return RemoteFileDownload(
      filename: _dispositionFilename(response.headers) ?? _safeLeaf(path),
      bytes: response.bodyBytes,
    );
  }

  @override
  Future<String?> downloadToFile(
    String path,
    File target, {
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    _checkActive();
    bool cancelled() =>
        _closed ||
        !(isCurrent?.call() ?? true) ||
        (isCancelled?.call() ?? false);
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(path)) {
      final kanban = _trustedKanban(path);
      if (kanban != null) {
        final headers = await dashboard.apiDownloadToFile(
          kanban.endpoint,
          target,
          queryParameters: kanban.queryParameters,
          maxBytes: maxLargeAttachmentBytes,
          onProgress: onProgress,
          isCancelled: cancelled,
        );
        _checkActive();
        return _dispositionFilename(headers) ??
            'attachment-${kanban.attachmentId}';
      }
      return _downloadUrlToFile(
        Uri.parse(path),
        target,
        maxBytes: maxLargeAttachmentBytes,
        onProgress: onProgress,
        isCancelled: cancelled,
      );
    }
    final headers = await dashboard.apiDownloadToFile(
      'fs/download',
      target,
      queryParameters: _scopedQuery({'path': path}, includeSession: true),
      maxBytes: maxLargeAttachmentBytes,
      onProgress: onProgress,
      isCancelled: cancelled,
    );
    _checkActive();
    return _dispositionFilename(headers) ?? _safeLeaf(path);
  }

  static String _safeLeaf(String path) {
    final leaf = path
        .split(RegExp(r'[/\\]'))
        .last
        .replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '')
        .trim();
    return leaf.isEmpty || leaf == '.' || leaf == '..' ? 'attachment' : leaf;
  }

  static String? _dispositionFilename(Map<String, String> headers) {
    final disposition = headers['content-disposition'] ?? '';
    final match = RegExp(
      r'''filename\*?=(?:UTF-8''|["'])?([^"';]+)''',
      caseSensitive: false,
    ).firstMatch(disposition);
    final raw = match?.group(1)?.trim();
    if (raw == null || raw.isEmpty) return null;
    String decoded;
    try {
      decoded = Uri.decodeComponent(raw);
    } on ArgumentError {
      decoded = raw;
    }
    final clean = decoded
        .split(RegExp(r'[/\\]'))
        .last
        .replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '')
        .trim();
    if (clean.isEmpty || clean == '.' || clean == '..') return null;
    return clean;
  }

  /// Streams a foreign HTTPS attachment straight into [target] on a separate
  /// unauthenticated client (no dashboard auth, cookies or client certificate).
  /// Validates every redirect hop before sending and removes partial files on
  /// error, cancel, or budget overflow.
  Future<String> _downloadUrlToFile(
    Uri initial,
    File target, {
    required int maxBytes,
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (maxBytes <= 0) throw ArgumentError.value(maxBytes, 'maxBytes');
    final client = _urlHttpClient ??= http.Client();
    var uri = initial;
    for (var redirects = 0; redirects <= 3; redirects++) {
      _checkActive();
      if (isCancelled?.call() == true) throw StateError('Download cancelled');
      if (uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        throw const FormatException(
          'Attachment URLs must use HTTPS without credentials',
        );
      }
      final request = http.Request('GET', uri)..followRedirects = false;
      final response = await client
          .send(request)
          .timeout(ApiClient.requestTimeout);
      if (_closed ||
          !(isCurrent?.call() ?? true) ||
          isCancelled?.call() == true) {
        await response.stream.listen((_) {}).cancel();
        throw StateError('Download cancelled');
      }
      if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        await response.stream.listen((_) {}).cancel();
        final location = response.headers['location'];
        if (location == null || redirects == 3) {
          throw const FormatException(
            'Attachment redirect limit exceeded or missing destination',
          );
        }
        uri = uri.resolve(location);
        continue;
      }
      if (response.statusCode != 200) {
        await response.stream.listen((_) {}).cancel();
        throw http.ClientException(
          'Attachment download failed: HTTP ${response.statusCode}',
        );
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
          if (_closed ||
              !(isCurrent?.call() ?? true) ||
              isCancelled?.call() == true) {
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
      return _dispositionFilename(response.headers) ??
          _safeLeaf(
            initial.pathSegments
                    .where((segment) => segment.isNotEmpty)
                    .lastOrNull ??
                'attachment',
          );
    }
    throw const FormatException('Attachment redirect limit exceeded');
  }

  /// URL-only image-generation results are not filesystem paths. Fetch them
  /// only after an explicit tap, on a separate client with no dashboard auth,
  /// cookies or client certificate. Validate every redirect before sending it.
  Future<RemoteFileDownload> _downloadUrl(Uri initial, {int? maxBytes}) async {
    final limit = maxBytes ?? maxDownloadBytes ?? maxAttachmentDownloadBytes;
    if (limit <= 0) throw ArgumentError.value(limit, 'maxDownloadBytes');
    final client = _urlHttpClient ??= http.Client();
    var uri = initial;
    for (var redirects = 0; redirects <= 3; redirects++) {
      if (_closed) throw StateError('Remote files client is closed');
      if (uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        throw const FormatException(
          'Attachment URLs must use HTTPS without credentials',
        );
      }
      final request = http.Request('GET', uri)..followRedirects = false;
      final response = await client
          .send(request)
          .timeout(ApiClient.requestTimeout);
      if (_closed) {
        await response.stream.listen((_) {}).cancel();
        throw StateError('Remote files client is closed');
      }
      if (const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        await response.stream.listen((_) {}).cancel();
        final location = response.headers['location'];
        if (location == null || redirects == 3) {
          throw const FormatException(
            'Attachment redirect limit exceeded or missing destination',
          );
        }
        uri = uri.resolve(location);
        continue;
      }
      if (response.statusCode != 200) {
        await response.stream.listen((_) {}).cancel();
        throw http.ClientException(
          'Attachment download failed: HTTP ${response.statusCode}',
        );
      }
      if ((response.contentLength ?? 0) > limit) {
        await response.stream.listen((_) {}).cancel();
        throw const DownloadSizeLimitException();
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(
        ApiClient.requestTimeout,
      )) {
        if (_closed) throw StateError('Remote files client is closed');
        if (bytes.length + chunk.length > limit) {
          throw const DownloadSizeLimitException();
        }
        bytes.add(chunk);
      }
      return RemoteFileDownload(
        filename:
            initial.pathSegments
                .where((segment) => segment.isNotEmpty)
                .lastOrNull ??
            'attachment',
        bytes: bytes.takeBytes(),
      );
    }
    throw const FormatException('Attachment redirect limit exceeded');
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _urlHttpClient?.close();
    if (closeDashboardOnClose) {
      dashboard.close();
    }
  }
}
