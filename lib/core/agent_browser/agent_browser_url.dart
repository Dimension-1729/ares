/// URL normalisation and validation for the in-app Agent Browser.
///
/// Mirrors stock Hermes `tools/open_preview_tool.py::_normalize_target` for
/// bare hosts/domains, while strictly enforcing that Ares only loads `http:`
/// and `https:` top-level URLs.
abstract final class AgentBrowserUrl {
  static final _loopbackHost = RegExp(
    r'^(localhost|127\.0\.0\.1|0\.0\.0\.0|\[::1\])(:\d+)?(/.*)?$',
    caseSensitive: false,
  );

  static final _bareDomain = RegExp(
    r'^[\w.-]+\.[a-z]{2,}(:\d+)?(/.*)?$',
    caseSensitive: false,
  );

  static final _windowsDrivePath = RegExp(r'^[a-zA-Z]:[\\/]');

  /// Normalises a bare domain or loopback host into an `http:` or `https:` URL
  /// while leaving explicit schemes and local file paths untouched so
  /// [validate] can reject them with an accurate error.
  static String normalize(String raw) {
    var value = raw.trim();
    if (value.startsWith('`') && value.endsWith('`') && value.length >= 2) {
      value = value.substring(1, value.length - 1).trim();
    } else if (value.startsWith('`') || value.endsWith('`')) {
      value = value.replaceAll(RegExp(r'^`+|`+$'), '').trim();
    }
    if (value.isEmpty ||
        value.contains('://') ||
        value.startsWith('/') ||
        value.startsWith('./') ||
        value.startsWith('../') ||
        value.startsWith('~') ||
        value.toLowerCase().startsWith('file:') ||
        _windowsDrivePath.hasMatch(value)) {
      return value;
    }
    if (_loopbackHost.hasMatch(value)) {
      return 'http://$value';
    }
    if (_bareDomain.hasMatch(value)) {
      return 'https://$value';
    }
    return value;
  }

  /// Validates and parses [raw] into an allowed `http:` or `https:` [Uri].
  ///
  /// Returns `(uri, null)` on success, or `(null, errorMessage)` on refusal.
  static ({Uri? uri, String? error}) validate(String raw) {
    final normalized = normalize(raw);
    if (normalized.isEmpty) {
      return (uri: null, error: 'Ares can only open web pages: URL is empty.');
    }
    if (normalized.startsWith('/') ||
        normalized.startsWith('./') ||
        normalized.startsWith('../') ||
        normalized.startsWith('~') ||
        _windowsDrivePath.hasMatch(normalized)) {
      return (
        uri: null,
        error:
            'Ares can only open web pages (http or https URLs); local file paths are not supported.',
      );
    }
    final parsed = Uri.tryParse(normalized);
    if (parsed == null) {
      return (
        uri: null,
        error:
            'Ares can only open web pages: "$normalized" is not a valid URL.',
      );
    }
    final scheme = parsed.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return (
        uri: null,
        error: scheme.isEmpty
            ? 'Ares can only open web pages (http or https URLs).'
            : 'Ares can only open web pages; "$scheme:" URLs are blocked.',
      );
    }
    if (parsed.host.trim().isEmpty) {
      return (
        uri: null,
        error: 'Ares can only open web pages: missing host in URL.',
      );
    }
    return (uri: parsed, error: null);
  }

  /// True only for `http:` and `https:` URLs with a non-empty host.
  /// Used by platform WebView navigation delegates to block scheme escapes.
  static bool isAllowedNavigationUrl(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    return (scheme == 'http' || scheme == 'https') &&
        uri.host.trim().isNotEmpty;
  }

  /// True when a `preview.close` target [closeUrl] matches the active
  /// [currentUrl]. An empty [closeUrl] always matches (close the whole pane).
  static bool matchesCloseTarget(String closeUrl, String currentUrl) {
    final trimmed = closeUrl.trim();
    if (trimmed.isEmpty) return true;
    final normalizedTarget = normalize(trimmed);
    if (normalizedTarget == currentUrl.trim()) return true;
    final a = Uri.tryParse(normalizedTarget);
    final b = Uri.tryParse(currentUrl.trim());
    if (a == null || b == null) return false;
    return a.scheme.toLowerCase() == b.scheme.toLowerCase() &&
        a.host.toLowerCase() == b.host.toLowerCase() &&
        a.port == b.port &&
        _trimTrailingSlash(a.path) == _trimTrailingSlash(b.path);
  }

  static String _trimTrailingSlash(String path) =>
      path.endsWith('/') && path.length > 1
      ? path.substring(0, path.length - 1)
      : path;
}
