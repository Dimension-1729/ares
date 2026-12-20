part of 'connection_manager.dart';

/// Only this fixed upgrade takes a Webapp host-terminal ticket. Never send a
/// chat bearer/cookie instead, including to HTTP or WebSocket redirects.
extension HostTerminalSocket on DashboardClient {
  Future<WebSocket> openHostTerminal({
    required String? profile,
    String? cwd,
    String? attach,
    bool close = false,
    required void Function() check,
  }) async {
    final base = Uri.parse(baseUrl);
    if (!secureHostTerminalOrigin(baseUrl)) {
      throw const FormatException('Unsafe terminal origin');
    }
    if ((attach != null && !validHostTerminalId(attach)) ||
        (close && attach == null) ||
        (gatewayProfile != null && gatewayProfile != profile)) {
      throw const FormatException('Invalid attachment');
    }
    final ticket =
        await _workspaceJson(
              ['webapp', 'socket-ticket'],
              query: {'socket': 'host-terminal'},
              check: check,
              mintHostTerminalTicket: true,
            )
            as String;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,512}$').hasMatch(ticket)) {
      throw const FormatException('Invalid ticket');
    }
    check();
    final uri = base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'host-terminal',
      ],
      queryParameters: {
        'profile': ?profile,
        'cwd': ?cwd,
        'attach': ?attach,
        if (close) 'action': 'close',
      },
    );
    final http = _TerminalUpgrade(_upgradeClient(), check);
    var opened = false;
    try {
      final socket = await WebSocket.connect(
        uri.toString(),
        customClient: http,
        headers: {
          ..._customHeaders,
          ...HermesSignInVault.instance.accessHeadersFor(uri),
        },
        protocols: ['hermes-gateway-v1', 'hermes-gateway-ticket.$ticket'],
      ).timeout(const Duration(seconds: 10));
      opened = true;
      // force-closing the client here kills the upgraded socket. Keep it
      // until that socket ends, including the frames that follow the greeting.
      unawaited(socket.done.whenComplete(() => http.close(force: true)));
      try {
        check();
      } catch (_) {
        unawaited(socket.close());
        rethrow;
      }
      return socket;
    } finally {
      if (!opened) http.close(force: true);
    }
  }
}

/// A workspace or host-terminal origin must be HTTPS, or plain HTTP on
/// loopback or on a private-network IPv4 literal, with no credentials, query
/// or fragment. Named plain-HTTP hosts may resolve anywhere, so they stay
/// excluded; IP literals inside the owner's own network (RFC1918 or a
/// Tailscale/CGNAT 100.64.0.0/10 address) sit behind the same trust boundary
/// the loopback exception already assumes, and are what the app's own docs
/// recommend for LAN and tailnet connections.
bool secureHostTerminalOrigin(String baseUrl) {
  final base = Uri.tryParse(baseUrl);
  if (base == null ||
      base.userInfo.isNotEmpty ||
      base.hasQuery ||
      base.hasFragment) {
    return false;
  }
  if (base.scheme == 'https') return true;
  if (base.scheme != 'http') return false;
  const loopback = {'127.0.0.1', '::1', 'localhost'};
  return loopback.contains(base.host) || _privateIPv4Literal(base.host);
}

/// True for a dotted-quad IPv4 literal inside 10/8, 172.16/12, 192.168/16 or
/// 100.64/10 (CGNAT, and therefore Tailscale). Anything else — including a
/// hostname or an IPv6 literal — is false.
bool _privateIPv4Literal(String host) {
  final m = RegExp(
        r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$',
      ).firstMatch(host) ??
      (host.startsWith('[') && host.endsWith(']')
          ? RegExp(
              r'^\[(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})\]$',
            ).firstMatch(host)
          : null);
  if (m == null) return false;
  final a = int.parse(m.group(1)!);
  final b = int.parse(m.group(2)!);
  if (a > 255 || b > 255) return false;
  if (a == 10) return true;
  if (a == 172 && b >= 16 && b <= 31) return true;
  if (a == 192 && b == 168) return true;
  if (a == 100 && b >= 64 && b <= 127) return true;
  return false;
}

bool validHostTerminalId(String id) =>
    RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(id);

class _TerminalUpgrade implements HttpClient {
  _TerminalUpgrade(this.inner, this.check);
  final HttpClient inner;
  final void Function() check;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri uri) async {
    check();
    final request = await inner.openUrl(method, uri);
    try {
      check();
    } catch (_) {
      request.abort();
      rethrow;
    }
    return request..followRedirects = false;
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Not an upgrade');
}
