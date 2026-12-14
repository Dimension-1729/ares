part of 'connection_manager.dart';

/// Closed `/api/plugins/ares_browser_view` transport: the live view of the
/// host's browser (`hermes_plugins/ares_browser_view`, docs/host-browser-view.md).
/// Callers supply typed requests, never raw paths, origins or a browser user.
final _hostBrowserTabId = RegExp(r'^[A-Za-z0-9_.:-]{1,128}$');
final _hostBrowserOwner = RegExp(r'^[a-z][a-z0-9_-]{0,31}$');
final _hostBrowserProfile = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');

/// What the host can show. [installed] is false when the Hermes server has no
/// `ares_browser_view` plugin (its route answers 404).
@immutable
final class HostBrowserStatus {
  const HostBrowserStatus({
    required this.installed,
    this.configured = false,
    this.reachable = false,
    this.browserRunning = false,
    this.input = false,
    this.keys = const {},
    this.maxText = 0,
  });

  static const notInstalled = HostBrowserStatus(installed: false);

  final bool installed;

  /// The Hermes profile names a browser server.
  final bool configured;

  /// Hermes can reach that browser server.
  final bool reachable;
  final bool browserRunning;

  /// The plugin forwards taps and keys.
  final bool input;

  /// Key names the plugin accepts for a key press.
  final Set<String> keys;

  /// Longest text one call may type.
  final int maxText;

  bool get ready => installed && configured && reachable;
}

@immutable
final class HostBrowserTab {
  const HostBrowserTab({
    required this.id,
    required this.owner,
    required this.url,
    required this.title,
  });

  final String id;

  /// Opaque token from the plugin naming whose browser the tab is in. Sent
  /// back unchanged; never a browser user id.
  final String owner;
  final String url;
  final String title;
}

/// One picture of a tab. [width] and [height] are the page's own pixel size.
@immutable
final class HostBrowserFrame {
  const HostBrowserFrame({
    required this.bytes,
    required this.etag,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final String etag;
  final int width;
  final int height;
}

/// One user input for a tab. Pointer positions are fractions of the frame.
sealed class HostBrowserInput {
  const HostBrowserInput();
}

final class HostBrowserClick extends HostBrowserInput {
  const HostBrowserClick(this.x, this.y);
  final double x;
  final double y;
}

final class HostBrowserType extends HostBrowserInput {
  const HostBrowserType(this.text);
  final String text;
}

final class HostBrowserPress extends HostBrowserInput {
  const HostBrowserPress(this.key);
  final String key;
}

final class HostBrowserScroll extends HostBrowserInput {
  const HostBrowserScroll(this.dy);
  final int dy;
}

final class HostBrowserNavigate extends HostBrowserInput {
  const HostBrowserNavigate(this.url);
  final String url;
}

enum HostBrowserHistory { back, forward, refresh }

final class HostBrowserHistoryMove extends HostBrowserInput {
  const HostBrowserHistoryMove(this.move);
  final HostBrowserHistory move;
}

/// The plugin refused one request (400, 404, 409) or the browser behind it is
/// not answering (502, 503). [detail] is the plugin's own short reason.
final class HostBrowserException implements Exception {
  const HostBrowserException(this.statusCode, this.detail);
  final int statusCode;
  final String detail;

  /// The tab is gone (closed, or the browser session ended).
  bool get tabGone => statusCode == 404;

  /// The browser server is not configured, not reachable or failed.
  bool get browserDown => statusCode == 502 || statusCode == 503;

  @override
  String toString() =>
      detail.isEmpty ? 'HTTP $statusCode' : 'HTTP $statusCode: $detail';
}

extension BrowserViewDashboardTransport on DashboardClient {
  String _hostBrowserProfileName() {
    final named = gatewayProfile;
    final profile = named == null || named.isEmpty ? 'default' : named;
    if (profile == 'current' || !_hostBrowserProfile.hasMatch(profile)) {
      throw const FormatException('Invalid profile id');
    }
    return profile;
  }

  Uri _hostBrowserUri(
    List<String> tail, [
    Map<String, String> query = const {},
  ]) {
    final base = Uri.parse(_baseUrl);
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'plugins',
        'ares_browser_view',
        ...tail,
      ],
      queryParameters: {'profile': _hostBrowserProfileName(), ...query},
    );
  }

  Future<({int status, Uint8List body, Map<String, String> headers})>
  _hostBrowserSend(
    String method,
    Uri uri, {
    Object? body,
    Map<String, String> headers = const {},
    required int maxBytes,
    required void Function() check,
  }) async {
    check();
    final request = http.Request(method, uri)..followRedirects = false;
    final auth = await _authHeaders();
    if (body == null) auth.remove('Content-Type');
    request.headers.addAll(auth);
    request.headers.addAll(headers);
    if (body != null) {
      request.bodyBytes = utf8.encode(jsonEncode(body));
      request.headers['Content-Type'] = 'application/json';
    }
    check();
    final response = await _http
        .send(request)
        .timeout(ApiClient.requestTimeout);
    final ok = response.statusCode == 200;
    final limit = ok ? maxBytes : 16 * 1024;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(
      ApiClient.requestTimeout,
    )) {
      check();
      if (bytes.length + chunk.length <= limit) {
        bytes.add(chunk);
      } else if (ok) {
        throw const FormatException('Host browser response too large');
      }
    }
    check();
    return (
      status: response.statusCode,
      body: bytes.takeBytes(),
      headers: response.headers,
    );
  }

  Never _hostBrowserFail(int status, Uint8List body) {
    if (const {400, 404, 409, 422, 502, 503}.contains(status)) {
      var detail = '';
      try {
        final decoded = jsonDecode(utf8.decode(body));
        if (decoded is Map && decoded['detail'] is String) {
          detail = decoded['detail'] as String;
        }
      } catch (_) {
        // A refusal without a JSON reason keeps its status only.
      }
      throw HostBrowserException(
        status,
        detail.length > 200 ? detail.substring(0, 200) : detail,
      );
    }
    throw DashboardHttpException(status);
  }

  /// Whether this Hermes can show its browser. A server without the plugin
  /// answers [HostBrowserStatus.notInstalled]; nothing else is inferred.
  Future<HostBrowserStatus> hostBrowserStatus({
    required void Function() check,
  }) async {
    final res = await _hostBrowserSend(
      'GET',
      _hostBrowserUri(const ['status']),
      maxBytes: 64 * 1024,
      check: check,
    );
    if (res.status == 404) return HostBrowserStatus.notInstalled;
    if (res.status != 200) _hostBrowserFail(res.status, res.body);
    final data = jsonDecode(utf8.decode(res.body));
    if (data is! Map || data['engine'] is! String) {
      // A 200 that is not this plugin (another service on the route).
      return HostBrowserStatus.notInstalled;
    }
    final keys = data['keys'];
    final maxText = data['max_text'];
    return HostBrowserStatus(
      installed: true,
      configured: data['configured'] == true,
      reachable: data['reachable'] == true,
      browserRunning: data['browser_running'] == true,
      input: data['input'] == true,
      keys: keys is List ? keys.whereType<String>().toSet() : const {},
      maxText: maxText is int && maxText > 0 ? maxText : 0,
    );
  }

  Future<List<HostBrowserTab>> hostBrowserTabs({
    required void Function() check,
  }) async {
    final res = await _hostBrowserSend(
      'GET',
      _hostBrowserUri(const ['tabs']),
      maxBytes: 512 * 1024,
      check: check,
    );
    if (res.status != 200) _hostBrowserFail(res.status, res.body);
    final data = jsonDecode(utf8.decode(res.body));
    final rows = data is Map ? data['tabs'] : null;
    if (rows is! List) throw const FormatException('Invalid tab list');
    return [
      for (final row in rows)
        if (row is Map &&
            row['id'] is String &&
            row['owner'] is String &&
            _hostBrowserTabId.hasMatch(row['id'] as String) &&
            _hostBrowserOwner.hasMatch(row['owner'] as String))
          HostBrowserTab(
            id: row['id'] as String,
            owner: row['owner'] as String,
            url: row['url'] is String ? row['url'] as String : '',
            title: row['title'] is String ? row['title'] as String : '',
          ),
    ];
  }

  /// The tab's current picture, or null when it has not changed since [etag].
  Future<HostBrowserFrame?> hostBrowserFrame(
    HostBrowserTab tab, {
    String? etag,
    int width = 1280,
    required void Function() check,
  }) async {
    if (!_hostBrowserTabId.hasMatch(tab.id) ||
        !_hostBrowserOwner.hasMatch(tab.owner)) {
      throw const FormatException('Invalid tab');
    }
    final res = await _hostBrowserSend(
      'GET',
      _hostBrowserUri(
        ['tabs', tab.id, 'frame'],
        {'owner': tab.owner, 'w': '${width.clamp(240, 1920)}'},
      ),
      headers: {
        if (etag != null && RegExp(r'^"[0-9a-f-]{1,80}"$').hasMatch(etag))
          'If-None-Match': etag,
      },
      maxBytes: 12 * 1024 * 1024,
      check: check,
    );
    if (res.status == 304) return null;
    if (res.status != 200) _hostBrowserFail(res.status, res.body);
    final type = res.headers['content-type'] ?? '';
    final size = RegExp(
      r'^(\d{1,5})x(\d{1,5})$',
    ).firstMatch(res.headers['x-ares-frame-size'] ?? '');
    if (!(type.startsWith('image/jpeg') || type.startsWith('image/png')) ||
        size == null ||
        res.body.isEmpty) {
      throw const FormatException('Invalid frame');
    }
    final frameWidth = int.parse(size.group(1)!);
    final frameHeight = int.parse(size.group(2)!);
    if (frameWidth == 0 || frameHeight == 0) {
      throw const FormatException('Invalid frame');
    }
    return HostBrowserFrame(
      bytes: res.body,
      etag: res.headers['etag'] ?? '',
      width: frameWidth,
      height: frameHeight,
    );
  }

  Future<void> hostBrowserInput(
    HostBrowserTab tab,
    HostBrowserInput input, {
    required void Function() check,
  }) async {
    if (!_hostBrowserTabId.hasMatch(tab.id) ||
        !_hostBrowserOwner.hasMatch(tab.owner)) {
      throw const FormatException('Invalid tab');
    }
    final body = <String, Object>{
      'owner': tab.owner,
      ...switch (input) {
        HostBrowserClick(:final x, :final y) => {
          'type': 'click',
          'x': x.clamp(0.0, 1.0),
          'y': y.clamp(0.0, 1.0),
        },
        HostBrowserType(:final text) => {'type': 'type', 'text': text},
        HostBrowserPress(:final key) => {'type': 'press', 'key': key},
        HostBrowserScroll(:final dy) => {
          'type': 'scroll',
          'dy': dy.clamp(-4000, 4000),
        },
        HostBrowserNavigate(:final url) => {'type': 'navigate', 'url': url},
        HostBrowserHistoryMove(:final move) => {'type': move.name},
      },
    };
    final res = await _hostBrowserSend(
      'POST',
      _hostBrowserUri(['tabs', tab.id, 'input']),
      body: body,
      maxBytes: 16 * 1024,
      check: check,
    );
    if (res.status != 200) _hostBrowserFail(res.status, res.body);
  }
}
