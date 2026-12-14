import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../services/connection_manager.dart'
    show DashboardHttpException, DownloadSizeLimitException;
import '../services/connection_mutation_barrier.dart';
import '../services/remote_files_client.dart';
import '../widgets/document_file_preview.dart' show isHtmlFilename;

/// Bounded streaming HTTP byte cap for local gateway HTML previews (256 KiB).
/// Matches the reader page limit and bounds memory before UTF-8/HTML parsing.
const int maxGatewayHtmlPreviewBytes = 256 * 1024;

/// Failure categories surfaced by [GatewayHtmlPreviewController].
enum GatewayHtmlPreviewError {
  unauthorized,
  notFound,
  tooLarge,
  unreadable,
  downloadFailed,
}

/// Immutable target parsed from an explicit `preview.open` gateway-host HTML
/// path (never a web URL, never an unsafe scheme, never a phone-local path).
@immutable
class GatewayHtmlPreviewTarget {
  const GatewayHtmlPreviewTarget({
    required this.path,
    required this.isRelative,
    required this.filename,
  });

  /// Exact path sent to the gateway's authenticated `/api/fs/download` route.
  /// Raw filesystem paths are preserved verbatim (including literal `%20`,
  /// `%25`, spaces and Unicode); `file:` URIs are decoded per RFC 8089.
  final String path;

  /// True for relative paths (`./a.html`, `../a.html`, `out/a.html`, `a.html`),
  /// which require a bound stored `session_id` for gateway cwd resolution.
  final bool isRelative;

  /// Safe display filename (guaranteed to pass [isHtmlFilename]).
  final String filename;

  static final RegExp _controlCharsRe = RegExp(r'[\x00-\x1f\x7f]');
  static final RegExp _windowsDriveRe = RegExp(r'^[A-Za-z]:[/\\]');
  static final RegExp _schemeRe = RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:');
  static final RegExp _fileSchemeRe = RegExp(r'^file:', caseSensitive: false);
  static final RegExp _windowsFileUriPathRe = RegExp(r'^/[A-Za-z]:/');
  static final RegExp _loopbackHostRe = RegExp(
    r'^(localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\])(:\d+)?(/.*)?$',
    caseSensitive: false,
  );
  static final RegExp _bareDomainWithPathRe = RegExp(
    r'^[\w.-]+\.[a-z]{2,}(:\d+)?/.*$',
    caseSensitive: false,
  );

  /// Parses [raw] into a gateway-host HTML file target, or returns `null` if
  /// [raw] is a web URL, an unsafe/custom scheme, a non-HTML path, or invalid.
  static GatewayHtmlPreviewTarget? tryParse(String raw) {
    var value = raw.trim();
    if (value.startsWith('`') && value.endsWith('`') && value.length >= 2) {
      value = value.substring(1, value.length - 1).trim();
    } else if (value.startsWith('`') || value.endsWith('`')) {
      value = value.replaceAll(RegExp(r'^`+|`+$'), '').trim();
    }
    if (value.isEmpty || _controlCharsRe.hasMatch(value)) return null;

    // 1. Explicit `file:` URI matching the existing local-host file policy
    //    (empty host or `localhost`, no query/fragment, HTML filename only).
    if (_fileSchemeRe.hasMatch(value)) {
      final uri = Uri.tryParse(value);
      if (uri == null ||
          uri.scheme.toLowerCase() != 'file' ||
          (uri.host.isNotEmpty && uri.host.toLowerCase() != 'localhost') ||
          uri.hasQuery ||
          uri.hasFragment) {
        return null;
      }
      final localUri = uri.host.isEmpty ? uri : uri.replace(host: '');
      final String path;
      try {
        if (_windowsFileUriPathRe.hasMatch(localUri.path)) {
          path = localUri.toFilePath(windows: true);
        } else {
          path = localUri.toFilePath(windows: false);
          if (!path.startsWith('/') || path.length <= 1) return null;
        }
      } on FormatException {
        return null;
      } on ArgumentError {
        return null;
      } on UnsupportedError {
        return null;
      }
      if (_controlCharsRe.hasMatch(path)) return null;
      final leaf = _htmlLeaf(path);
      if (leaf == null) return null;
      return GatewayHtmlPreviewTarget(
        path: path,
        isRelative: false,
        filename: leaf,
      );
    }

    // 2. Explicit Windows drive path (`C:\...` or `C:/...`) before generic
    //    scheme check so `C:` is not misclassified as a URL scheme.
    if (_windowsDriveRe.hasMatch(value)) {
      final leaf = _htmlLeaf(value);
      if (leaf == null) return null;
      return GatewayHtmlPreviewTarget(
        path: value,
        isRelative: false,
        filename: leaf,
      );
    }

    // 3. Never reinterpret any explicit URL scheme (`http:`, `https:`,
    //    `javascript:`, `data:`, `blob:`, `intent:`, `hermes:`, custom, etc.)
    //    as a local filename.
    if (_schemeRe.hasMatch(value) || value.contains('://')) {
      return null;
    }

    // 4. Absolute POSIX path (`/path/to/template.html`), excluding
    //    protocol-relative URLs (`//example.com/...`).
    if (value.startsWith('/')) {
      if (value.startsWith('//') || value.length <= 1) return null;
      final leaf = _htmlLeaf(value);
      if (leaf == null) return null;
      return GatewayHtmlPreviewTarget(
        path: value,
        isRelative: false,
        filename: leaf,
      );
    }

    // 5. Home-relative path (`~/...` or `~\...`).
    if (value.startsWith('~/') || value.startsWith(r'~\')) {
      final leaf = _htmlLeaf(value);
      if (leaf == null) return null;
      return GatewayHtmlPreviewTarget(
        path: value,
        isRelative: false,
        filename: leaf,
      );
    }

    // 6. Explicit relative path (`./...`, `../...`, `.\...`, `..\...`).
    if (value.startsWith('./') ||
        value.startsWith('../') ||
        value.startsWith(r'.\') ||
        value.startsWith(r'..\')) {
      final leaf = _htmlLeaf(value);
      if (leaf == null) return null;
      return GatewayHtmlPreviewTarget(
        path: value,
        isRelative: true,
        filename: leaf,
      );
    }

    // 7. Unprefixed relative HTML path (`out/template.html` or `template.html`),
    //    only when it cannot be a loopback host, bare domain URL, query/hash
    //    address, or scheme/port host.
    if (_loopbackHostRe.hasMatch(value) ||
        _bareDomainWithPathRe.hasMatch(value) ||
        value.contains(':') ||
        value.contains('?') ||
        value.contains('#')) {
      return null;
    }
    final leaf = _htmlLeaf(value);
    if (leaf == null) return null;
    return GatewayHtmlPreviewTarget(
      path: value,
      isRelative: true,
      filename: leaf,
    );
  }

  static String? _htmlLeaf(String path) {
    final leaf = path.split(RegExp(r'[/\\]')).last.trim();
    if (leaf.isEmpty || leaf == '.' || leaf == '..') return null;
    if (!isHtmlFilename(leaf)) return null;
    final dot = leaf.lastIndexOf('.');
    if (dot <= 0) return null;
    return leaf;
  }

  @override
  bool operator ==(Object other) =>
      other is GatewayHtmlPreviewTarget &&
      other.path == path &&
      other.isRelative == isRelative &&
      other.filename == filename;

  @override
  int get hashCode => Object.hash(path, isRelative, filename);
}

/// Captured gateway/account/profile/session/runtime ownership snapshot for a
/// single local gateway HTML preview fetch.
@immutable
class GatewayHtmlPreviewScope {
  const GatewayHtmlPreviewScope({
    required this.connectionId,
    required this.accountEpoch,
    required this.profile,
    required this.storedSessionId,
    required this.runtimeId,
    required this.bindingEpoch,
  });

  final String connectionId;
  final Object? accountEpoch;
  final String? profile;
  final String? storedSessionId;
  final String? runtimeId;
  final int bindingEpoch;
}

typedef GatewayHtmlFilesClientFactory =
    RemoteFilesDataSource Function({
      required String? sessionId,
      required int maxDownloadBytes,
    });

/// Per-chat controller for sandboxed local gateway HTML previews opened via
/// explicit `preview.open` events targeting host HTML paths.
///
/// Separate from the live Agent Browser: fetches bounded bytes through the
/// owning authenticated gateway `/api/fs/download` route (with session context
/// where bound), never loads arbitrary `file://` URLs into the live browser
/// WebView, and fences every await against close, replacement, reload,
/// disposal, session/runtime rebinding (including ABA), and account mutations.
class GatewayHtmlPreviewController extends ChangeNotifier {
  GatewayHtmlPreviewController({
    required this.createFilesClient,
    required this.captureScope,
    required this.isScopeCurrent,
    this.maxBytes = maxGatewayHtmlPreviewBytes,
  }) {
    ConnectionMutationBarrier.addListener(_onAccountMutation);
  }

  final GatewayHtmlFilesClientFactory createFilesClient;
  final GatewayHtmlPreviewScope Function() captureScope;
  final bool Function(GatewayHtmlPreviewScope scope) isScopeCurrent;
  final int maxBytes;

  bool _disposed = false;
  bool _isOpen = false;
  bool _sheetExpanded = true;
  GatewayHtmlPreviewTarget? _target;
  GatewayHtmlPreviewScope? _activeScope;
  String _label = '';
  bool _loading = false;
  GatewayHtmlPreviewError? _error;
  String? _htmlText;
  int _generation = 0;
  int _contentRevision = 0;
  RemoteFilesDataSource? _activeClient;

  bool get isDisposed => _disposed;
  bool get isOpen => _isOpen;
  bool get sheetExpanded => _sheetExpanded;
  GatewayHtmlPreviewTarget? get target => _target;
  String get path => _target?.path ?? '';
  String get filename => _target?.filename ?? '';
  String get label => _label;
  bool get loading => _loading;
  GatewayHtmlPreviewError? get error => _error;
  String? get htmlText => _htmlText;
  int get contentRevision => _contentRevision;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void setSheetExpanded(bool expanded) {
    if (_disposed || _sheetExpanded == expanded) return;
    _sheetExpanded = expanded;
    _notify();
  }

  /// Opens [target] by starting a fresh bounded authenticated download from the
  /// owning gateway. Re-opening the same path forces a reload so regenerated
  /// templates refresh cleanly.
  Future<void> open(
    GatewayHtmlPreviewTarget target, {
    String label = '',
  }) async {
    if (_disposed) return;
    final scope = captureScope();
    if (!isScopeCurrent(scope)) return;

    final gen = ++_generation;
    _cancelActiveClient();
    _isOpen = true;
    _sheetExpanded = true;
    _target = target;
    _activeScope = scope;
    _label = label.trim();
    _loading = true;
    _error = null;
    _htmlText = null;
    _notify();

    await _fetch(gen: gen, target: target, scope: scope);
  }

  /// Re-fetches the currently open HTML path from the gateway within the same
  /// valid ownership scope.
  Future<void> reload() async {
    if (_disposed || !_isOpen) return;
    final currentTarget = _target;
    final previousScope = _activeScope;
    if (currentTarget == null || previousScope == null) return;
    if (!isScopeCurrent(previousScope)) {
      close();
      return;
    }
    await open(currentTarget, label: _label);
  }

  /// Closes the preview when [target] is empty or matches the currently open
  /// local HTML file path. Cancels any in-flight download immediately.
  bool close({String target = ''}) {
    if (!_isOpen) return false;
    if (!matchesCloseTarget(target)) return false;
    _generation++;
    _cancelActiveClient();
    _isOpen = false;
    _sheetExpanded = true;
    _target = null;
    _activeScope = null;
    _label = '';
    _loading = false;
    _error = null;
    _htmlText = null;
    _notify();
    return true;
  }

  /// True when a `preview.close` target matches the active local HTML path.
  /// Empty target matches any open preview.
  bool matchesCloseTarget(String closeTarget) {
    final trimmed = closeTarget.trim();
    if (trimmed.isEmpty) return true;
    final current = _target;
    if (current == null) return false;
    if (trimmed == current.path) return true;
    final parsed = GatewayHtmlPreviewTarget.tryParse(trimmed);
    if (parsed != null && parsed.path == current.path) return true;
    return false;
  }

  /// Cancels any active transfer and closes the preview if its captured scope
  /// is no longer current (for example after `storedId`/`runtimeId` change or
  /// account mutation).
  void invalidateForScopeChange() {
    if (_disposed) return;
    final scope = _activeScope;
    if (scope == null) return;
    if (isScopeCurrent(scope)) return;
    close();
  }

  void _onAccountMutation() {
    invalidateForScopeChange();
  }

  bool _isGenerationCurrent(int gen, GatewayHtmlPreviewScope scope) =>
      !_disposed && _generation == gen && isScopeCurrent(scope);

  void _cancelActiveClient() {
    final active = _activeClient;
    _activeClient = null;
    if (active is RemoteFilesClient) {
      active.close();
    }
  }

  Future<void> _fetch({
    required int gen,
    required GatewayHtmlPreviewTarget target,
    required GatewayHtmlPreviewScope scope,
  }) async {
    if (!_isGenerationCurrent(gen, scope)) return;
    RemoteFilesDataSource? client;
    try {
      client = createFilesClient(
        sessionId: scope.storedSessionId,
        maxDownloadBytes: maxBytes,
      );
      _activeClient = client;
      final download = await client.download(target.path);
      if (!_isGenerationCurrent(gen, scope)) return;
      if (download.bytes.length > maxBytes) {
        _htmlText = null;
        _error = GatewayHtmlPreviewError.tooLarge;
        return;
      }
      final text = decodeHtmlPreviewBytes(download.bytes);
      if (text == null) {
        _htmlText = null;
        _error = GatewayHtmlPreviewError.unreadable;
        return;
      }
      _htmlText = text;
      _error = null;
      _contentRevision++;
    } catch (error) {
      if (!_isGenerationCurrent(gen, scope)) return;
      _htmlText = null;
      _error = classifyError(error);
    } finally {
      if (identical(_activeClient, client)) {
        _activeClient = null;
      }
      if (client is RemoteFilesClient) {
        client.close();
      }
      if (_isGenerationCurrent(gen, scope)) {
        _loading = false;
        _notify();
      }
    }
  }

  /// Decodes UTF-8 HTML bytes while rejecting empty or binary payloads.
  static String? decodeHtmlPreviewBytes(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    final sampleLength = bytes.length > 8192 ? 8192 : bytes.length;
    var controls = 0;
    for (var i = 0; i < sampleLength; i++) {
      final b = bytes[i];
      if (b == 0) return null;
      if (b < 32 && b != 9 && b != 10 && b != 13) controls++;
    }
    if (controls > sampleLength ~/ 10) return null;
    var decoded = utf8.decode(bytes, allowMalformed: true);
    if (decoded.startsWith('\uFEFF')) {
      decoded = decoded.substring(1);
    }
    return decoded;
  }

  static GatewayHtmlPreviewError classifyError(Object error) {
    if (error is DownloadSizeLimitException) {
      return GatewayHtmlPreviewError.tooLarge;
    }
    if (error is DashboardHttpException) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        return GatewayHtmlPreviewError.unauthorized;
      }
      if (error.statusCode == 404) {
        return GatewayHtmlPreviewError.notFound;
      }
    }
    if (error is http.ClientException) {
      final msg = error.message;
      if (msg.contains('HTTP 401') || msg.contains('HTTP 403')) {
        return GatewayHtmlPreviewError.unauthorized;
      }
      if (msg.contains('HTTP 404')) {
        return GatewayHtmlPreviewError.notFound;
      }
    }
    return GatewayHtmlPreviewError.downloadFailed;
  }

  /// Honest refusal returned to Hermes when `preview.act` or `preview.read`
  /// targets a chat currently showing a sandboxed local HTML file preview.
  static Map<String, Object?> unsupportedActionError() => const {
    'success': false,
    'error': 'local_html_preview_unsupported',
    'message':
        'This preview is showing a sandboxed local HTML file, not an interactive Agent browser page. Interactive browser actions and live DOM reads are not supported.',
  };

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ConnectionMutationBarrier.removeListener(_onAccountMutation);
    _generation++;
    _cancelActiveClient();
    _isOpen = false;
    _target = null;
    _activeScope = null;
    _htmlText = null;
    super.dispose();
  }
}
