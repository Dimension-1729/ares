// The closed `/api/plugins/ares_browser_view` transport: routes, the server's
// answers and what the client refuses to send.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _tab = HostBrowserTab(
  id: 'tab-1',
  owner: 'profile',
  url: 'https://example.com/',
  title: 'Example',
);

DashboardClient _client(
  Future<http.Response> Function(http.Request request) handler, {
  String? profile,
}) {
  final client = DashboardClient(
    host: 'gw.test',
    proxied: true,
    gatewayProfile: profile,
    httpClient: MockClient(handler),
  );
  addTearDown(client.close);
  return client;
}

void _check() {}

void main() {
  test('status reads the plugin and names the launch profile', () async {
    late http.Request seen;
    final client = _client((request) async {
      seen = request;
      return http.Response(
        jsonEncode({
          'api': 1,
          'engine': 'camofox',
          'configured': true,
          'reachable': true,
          'browser_running': true,
          'input': true,
          'keys': ['Enter', 'Tab', 7],
          'max_text': 2000,
        }),
        200,
      );
    });
    final status = await client.hostBrowserStatus(check: _check);
    expect(seen.method, 'GET');
    expect(seen.url.path, '/api/plugins/ares_browser_view/status');
    expect(seen.url.queryParameters, {'profile': 'default'});
    expect(seen.followRedirects, isFalse);
    expect(status.installed, isTrue);
    expect(status.ready, isTrue);
    expect(status.input, isTrue);
    expect(status.keys, {'Enter', 'Tab'});
    expect(status.maxText, 2000);
  });

  test('a named gateway profile scopes every route', () async {
    final seen = <Uri>[];
    final client = _client((request) async {
      seen.add(request.url);
      return http.Response(jsonEncode({'engine': 'camofox', 'tabs': []}), 200);
    }, profile: 'work');
    await client.hostBrowserStatus(check: _check);
    await client.hostBrowserTabs(check: _check);
    expect(seen.map((u) => u.queryParameters['profile']), ['work', 'work']);
  });

  test('a server without the plugin is not installed, not an error', () async {
    final missing = _client(
      (_) async => http.Response('{"detail":"Not Found"}', 404),
    );
    expect((await missing.hostBrowserStatus(check: _check)).installed, isFalse);
    // Another service answering 200 on the route is not the plugin either.
    final other = _client((_) async => http.Response('{"ok":true}', 200));
    expect((await other.hostBrowserStatus(check: _check)).installed, isFalse);
  });

  test('status with an unconfigured or stopped browser is not ready', () async {
    final client = _client(
      (_) async => http.Response(
        jsonEncode({
          'engine': 'camofox',
          'configured': true,
          'reachable': false,
        }),
        200,
      ),
    );
    final status = await client.hostBrowserStatus(check: _check);
    expect(status.installed, isTrue);
    expect(status.configured, isTrue);
    expect(status.ready, isFalse);
  });

  test('a dashboard refusal surfaces as its HTTP status', () async {
    final client = _client((_) async => http.Response('nope', 401));
    await expectLater(
      client.hostBrowserStatus(check: _check),
      throwsA(
        isA<DashboardHttpException>().having(
          (e) => e.statusCode,
          'status',
          401,
        ),
      ),
    );
  });

  test('tabs keep only well-formed rows', () async {
    final client = _client(
      (request) async => http.Response(
        jsonEncode({
          'engine': 'camofox',
          'tabs': [
            {
              'id': 'tab-1',
              'owner': 'profile',
              'url': 'https://example.com/',
              'title': 'Example',
            },
            {'id': '../x', 'owner': 'profile', 'url': 'u', 'title': 't'},
            {'id': 'tab-2', 'owner': 'Hermes_User', 'url': 'u', 'title': 't'},
            {'id': 'tab-3', 'owner': 'profile'},
            'junk',
          ],
        }),
        200,
      ),
    );
    final tabs = await client.hostBrowserTabs(check: _check);
    expect(tabs.map((t) => t.id), ['tab-1', 'tab-3']);
    expect(tabs.first.title, 'Example');
    expect(tabs.last.url, '');
  });

  test('tabs from a stopped browser are a typed failure', () async {
    final client = _client(
      (_) async => http.Response(
        jsonEncode({'detail': 'Camofox is not reachable from Hermes.'}),
        503,
      ),
    );
    await expectLater(
      client.hostBrowserTabs(check: _check),
      throwsA(
        isA<HostBrowserException>()
            .having((e) => e.browserDown, 'browserDown', isTrue)
            .having((e) => e.detail, 'detail', contains('not reachable')),
      ),
    );
  });

  test('a frame carries its picture, size and tag; 304 is no change', () async {
    final requests = <http.Request>[];
    final client = _client((request) async {
      requests.add(request);
      if (request.headers['If-None-Match'] == '"abc123-800"') {
        return http.Response('', 304);
      }
      return http.Response.bytes(
        Uint8List.fromList([1, 2, 3]),
        200,
        headers: {
          'content-type': 'image/jpeg',
          'etag': '"abc123-800"',
          'x-ares-frame-size': '1280x720',
        },
      );
    });
    final frame = await client.hostBrowserFrame(
      _tab,
      width: 800,
      check: _check,
    );
    expect(frame!.bytes, [1, 2, 3]);
    expect(
      (frame.width, frame.height, frame.etag),
      (1280, 720, '"abc123-800"'),
    );
    expect(
      requests.single.url.path,
      '/api/plugins/ares_browser_view/tabs/tab-1/frame',
    );
    expect(requests.single.url.queryParameters, {
      'profile': 'default',
      'owner': 'profile',
      'w': '800',
    });
    expect(requests.single.headers.containsKey('If-None-Match'), isFalse);
    expect(requests.single.headers.containsKey('Content-Type'), isFalse);

    final again = await client.hostBrowserFrame(
      _tab,
      etag: frame.etag,
      width: 800,
      check: _check,
    );
    expect(again, isNull);
  });

  test('a frame that is not a sized picture is refused', () async {
    Future<void> refused(Map<String, String> headers, List<int> body) =>
        expectLater(
          _client(
            (_) async => http.Response.bytes(body, 200, headers: headers),
          ).hostBrowserFrame(_tab, check: _check),
          throwsFormatException,
        );
    await refused(
      {'content-type': 'text/html', 'x-ares-frame-size': '10x10'},
      [1],
    );
    await refused({'content-type': 'image/png'}, [1]);
    await refused(
      {'content-type': 'image/png', 'x-ares-frame-size': '0x10'},
      [1],
    );
    await refused({
      'content-type': 'image/png',
      'x-ares-frame-size': '10x10',
    }, []);
  });

  test('the frame width is kept inside what the plugin accepts', () async {
    final widths = <String?>[];
    final client = _client((request) async {
      widths.add(request.url.queryParameters['w']);
      return http.Response('', 304);
    });
    await client.hostBrowserFrame(_tab, width: 20, check: _check);
    await client.hostBrowserFrame(_tab, width: 99999, check: _check);
    expect(widths, ['240', '1920']);
  });

  test('a malformed tag is not sent back', () async {
    late http.Request seen;
    final client = _client((request) async {
      seen = request;
      return http.Response('', 304);
    });
    await client.hostBrowserFrame(
      _tab,
      etag: '"x"\r\nX-Evil: 1',
      check: _check,
    );
    expect(seen.headers.containsKey('If-None-Match'), isFalse);
  });

  test('a closed tab is a typed failure', () async {
    final client = _client(
      (_) async => http.Response(
        jsonEncode({'detail': 'Camofox answered HTTP 404.'}),
        404,
      ),
    );
    await expectLater(
      client.hostBrowserFrame(_tab, check: _check),
      throwsA(
        isA<HostBrowserException>().having((e) => e.tabGone, 'gone', isTrue),
      ),
    );
  });

  test('each input is one typed JSON body', () async {
    final bodies = <Object?>[];
    late http.Request last;
    final client = _client((request) async {
      last = request;
      bodies.add(jsonDecode(request.body));
      return http.Response('{"ok":true}', 200);
    });
    Future<void> send(HostBrowserInput input) =>
        client.hostBrowserInput(_tab, input, check: _check);
    await send(const HostBrowserClick(0.25, 1.5));
    await send(const HostBrowserType('hello'));
    await send(const HostBrowserPress('Enter'));
    await send(const HostBrowserScroll(-99999));
    await send(const HostBrowserNavigate('example.org'));
    await send(const HostBrowserHistoryMove(HostBrowserHistory.back));
    await send(const HostBrowserHistoryMove(HostBrowserHistory.forward));
    await send(const HostBrowserHistoryMove(HostBrowserHistory.refresh));
    expect(last.method, 'POST');
    expect(last.url.path, '/api/plugins/ares_browser_view/tabs/tab-1/input');
    expect(last.headers['Content-Type'], 'application/json');
    expect(bodies, [
      {'owner': 'profile', 'type': 'click', 'x': 0.25, 'y': 1.0},
      {'owner': 'profile', 'type': 'type', 'text': 'hello'},
      {'owner': 'profile', 'type': 'press', 'key': 'Enter'},
      {'owner': 'profile', 'type': 'scroll', 'dy': -4000},
      {'owner': 'profile', 'type': 'navigate', 'url': 'example.org'},
      {'owner': 'profile', 'type': 'back'},
      {'owner': 'profile', 'type': 'forward'},
      {'owner': 'profile', 'type': 'refresh'},
    ]);
  });

  test('a refused input keeps the plugin reason', () async {
    final client = _client(
      (_) async => http.Response(
        jsonEncode({'detail': 'only http and https addresses can be opened'}),
        400,
      ),
    );
    await expectLater(
      client.hostBrowserInput(
        _tab,
        const HostBrowserNavigate('file:///etc/passwd'),
        check: _check,
      ),
      throwsA(
        isA<HostBrowserException>()
            .having((e) => e.statusCode, 'status', 400)
            .having((e) => e.detail, 'detail', contains('http and https')),
      ),
    );
  });

  test(
    'a tab or owner the client could not have been given is never sent',
    () async {
      var requests = 0;
      final client = _client((_) async {
        requests++;
        return http.Response('{"ok":true}', 200);
      });
      for (final bad in const [
        HostBrowserTab(id: '../status', owner: 'profile', url: '', title: ''),
        HostBrowserTab(id: 'tab 1', owner: 'profile', url: '', title: ''),
        HostBrowserTab(
          id: 'tab-1',
          owner: 'hermes_0b2c/..',
          url: '',
          title: '',
        ),
        HostBrowserTab(id: 'tab-1', owner: '', url: '', title: ''),
      ]) {
        await expectLater(
          client.hostBrowserFrame(bad, check: _check),
          throwsFormatException,
        );
        await expectLater(
          client.hostBrowserInput(
            bad,
            const HostBrowserPress('Enter'),
            check: _check,
          ),
          throwsFormatException,
        );
      }
      expect(requests, 0);
    },
  );

  test('a stale owner stops before anything is sent', () async {
    var requests = 0;
    final client = _client((_) async {
      requests++;
      return http.Response('{}', 200);
    });
    await expectLater(
      client.hostBrowserTabs(check: () => throw StateError('stale')),
      throwsStateError,
    );
    expect(requests, 0);
  });

  test('an oversized answer is refused rather than buffered', () async {
    final client = _client(
      (_) async => http.Response.bytes(Uint8List(70 * 1024), 200),
    );
    await expectLater(
      client.hostBrowserStatus(check: _check),
      throwsFormatException,
    );
  });
}
