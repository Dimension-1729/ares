import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/preview/gateway_html_preview_controller.dart';
import 'package:hermes_android/core/render/rich_transcript.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_files_client.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/gateway_html_preview_pane.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_agent_browser_engine.dart';

class _TrackingHttpClient extends http.BaseClient {
  _TrackingHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(
    http.BaseRequest request,
    _TrackingHttpClient client,
  )
  _handler;

  bool closed = false;
  int closeCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _handler(request, this);

  @override
  void close() {
    closed = true;
    closeCount++;
  }
}

class _RecordedDownloadRequest {
  _RecordedDownloadRequest({
    required this.uri,
    required this.headers,
    required this.client,
  });

  final Uri uri;
  final Map<String, String> headers;
  final _TrackingHttpClient client;
}

class _PreviewTestGateway extends NextGenGateway {
  _PreviewTestGateway(
    super.connection, {
    required this.onFileRequest,
  }) : super(
         dashboard: DashboardClient.fromConnection(
           connection,
           httpClient: MockClient((_) async => http.Response('{}', 200)),
         ),
       );

  Future<http.StreamedResponse> Function(
    http.BaseRequest request,
    _TrackingHttpClient client,
  )
  onFileRequest;

  final List<_RecordedDownloadRequest> fileRequests = [];
  final List<_TrackingHttpClient> createdClients = [];

  @override
  void start() {}

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => {};

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => throw StateError('not connected');

  @override
  RemoteFilesClient createFilesClient({
    String? sessionId,
    int? maxDownloadBytes,
  }) {
    late final _TrackingHttpClient httpClient;
    httpClient = _TrackingHttpClient((request, client) {
      fileRequests.add(
        _RecordedDownloadRequest(
          uri: request.url,
          headers: Map<String, String>.from(request.headers),
          client: client,
        ),
      );
      return onFileRequest(request, client);
    });
    createdClients.add(httpClient);
    return RemoteFilesClient.fromConnection(
      connection,
      profile: profile,
      sessionId: sessionId,
      maxDownloadBytes: maxDownloadBytes,
      httpClient: httpClient,
    );
  }
}

http.StreamedResponse _htmlResponse(
  String html, {
  int statusCode = 200,
  bool includeContentLength = true,
}) {
  final bytes = utf8.encode(html);
  return http.StreamedResponse(
    Stream<List<int>>.value(bytes),
    statusCode,
    contentLength: includeContentLength ? bytes.length : null,
    headers: const {'content-type': 'text/html; charset=utf-8'},
  );
}

SavedConnection _scopedConnection({
  String id = 'html-preview-conn',
  String profile = 'work',
}) => SavedConnection(
  id: id,
  label: 'Work Host',
  host: 'hermes.example',
  port: 8642,
  apiKey: '',
  useHttps: true,
  dashboardPortOverride: 9443,
  dashboardPrefix: '/prefix',
  dashboardProxied: true,
  gatewayProfile: profile,
  deploymentToken: 'deploy-tok',
  customHeaders: const {'X-Custom-Header': 'custom-val'},
  singleLogin: true,
  signInMethod: 'none',
);

Widget _wrapNg({
  required ConnectionManager manager,
  required NextGenGateway gateway,
  required Widget child,
  Size size = const Size(1100, 760),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: preferredSupportedLocales(),
      theme: nextGenTheme(Brightness.dark, NextGenLook()),
      builder: (_, inner) => NgLocalizationScope(child: inner!),
      home: NgScope(
        connManager: manager,
        gateway: gateway,
        connections: [gateway.connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: child,
      ),
    ),
  );
}

Future<void> _settleAsync() async {
  for (var i = 0; i < 12; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<void> _pumpFrames(WidgetTester tester, {int count = 8}) async {
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AgentBrowserPlatform originalPlatform;
  late FakeAgentBrowserEngine fakeEngine;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    originalPlatform = AgentBrowserPlatform.instance;
    fakeEngine = FakeAgentBrowserEngine();
    AgentBrowserPlatform.instance = AgentBrowserPlatform(
      engineFactory: () => fakeEngine,
      supportedOverride: true,
      linuxOverride: false,
      parkedAutomotiveOverride: false,
    );
    AgentBrowserPlatform.enabledNotifier.value = false;
  });

  tearDown(() {
    AgentBrowserPlatform.instance = originalPlatform;
    AgentBrowserPlatform.enabledNotifier.value = false;
  });

  group('GatewayHtmlPreviewTarget', () {
    test('parses supported POSIX, home, Windows, file URI and relative HTML paths', () {
      expect(
        GatewayHtmlPreviewTarget.tryParse('/absolute/template.html'),
        const GatewayHtmlPreviewTarget(
          path: '/absolute/template.html',
          isRelative: false,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('`/tmp/my%20report%25v2.HTML`'),
        const GatewayHtmlPreviewTarget(
          path: '/tmp/my%20report%25v2.HTML',
          isRelative: false,
          filename: 'my%20report%25v2.HTML',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('~/reports/summary.htm'),
        const GatewayHtmlPreviewTarget(
          path: '~/reports/summary.htm',
          isRelative: false,
          filename: 'summary.htm',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse(r'C:\Users\me\template.html'),
        const GatewayHtmlPreviewTarget(
          path: r'C:\Users\me\template.html',
          isRelative: false,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('D:/work/view.xhtml'),
        const GatewayHtmlPreviewTarget(
          path: 'D:/work/view.xhtml',
          isRelative: false,
          filename: 'view.xhtml',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('file:///Users/me/my%20template.html'),
        const GatewayHtmlPreviewTarget(
          path: '/Users/me/my template.html',
          isRelative: false,
          filename: 'my template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('file://localhost/tmp/template.html'),
        const GatewayHtmlPreviewTarget(
          path: '/tmp/template.html',
          isRelative: false,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('file:///C:/Users/me/template.html'),
        const GatewayHtmlPreviewTarget(
          path: r'C:\Users\me\template.html',
          isRelative: false,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('./template.html'),
        const GatewayHtmlPreviewTarget(
          path: './template.html',
          isRelative: true,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('../out/template.html'),
        const GatewayHtmlPreviewTarget(
          path: '../out/template.html',
          isRelative: true,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('out/template.html'),
        const GatewayHtmlPreviewTarget(
          path: 'out/template.html',
          isRelative: true,
          filename: 'template.html',
        ),
      );
      expect(
        GatewayHtmlPreviewTarget.tryParse('template.html'),
        const GatewayHtmlPreviewTarget(
          path: 'template.html',
          isRelative: true,
          filename: 'template.html',
        ),
      );
    });

    test('never reinterprets web URLs, unsafe/custom schemes or non-HTML paths', () {
      const rejected = [
        '',
        '   ',
        'https://example.com/template.html',
        'http://localhost:3000/template.html',
        'example.com/template.html',
        'sub.domain.org/docs/index.html',
        'localhost:8080/index.html',
        '127.0.0.1:5173/index.html',
        '//example.com/template.html',
        'javascript:alert(1)//template.html',
        'data:text/html,<h1>hi</h1>',
        'data:text/html,/tmp/template.html',
        'intent://scan/template.html',
        'hermes://open/template.html',
        'blob:https://example.com/template.html',
        'custom:template.html',
        'sandbox:/tmp/template.html',
        'file://evil.example/tmp/template.html',
        'file:///tmp/template.html?token=1',
        'file:///tmp/template.html#frag',
        'file:///etc/passwd',
        '/etc/hosts',
        '~/notes.md',
        r'C:\Users\me\secret.txt',
        '/tmp/.html',
        '/tmp/bad\nname.html',
      ];
      for (final raw in rejected) {
        expect(
          GatewayHtmlPreviewTarget.tryParse(raw),
          isNull,
          reason: 'should reject $raw',
        );
      }
    });
  });

  group('NextGen NgChatView preview.open HTML preview', () {
    testWidgets(
      'renders sandboxed gateway HTML via preview.open with Agent browser OFF, preserves exact auth/profile/session, and refuses preview.act honestly',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        const templateHtml = '''
<!doctype html>
<html>
<head>
  <style>h1 { color: #0ea5e9; }</style>
  <script src="https://evil.example/remote.js"></script>
</head>
<body>
  <h1>Invoice #42</h1>
  <p>Total due: \$120.00</p>
  <script>document.body.dataset.ready = "1";</script>
  <iframe src="https://evil.example/frame"></iframe>
</body>
</html>
''';
        final gateway = _PreviewTestGateway(
          _scopedConnection(),
          onFileRequest: (_, _) async => _htmlResponse(templateHtml),
        );
        final chat = NgChatController(
          gateway,
          sessionId: 'stored-own',
          title: 'Invoice Chat',
        )..runtimeId = 'rt-own';
        // Existing history mentioning an HTML path must NOT trigger eager download.
        chat.items.add(
          NgAssistantItem('a1', open: false)
            ..text = 'Created /absolute/unopened.html and MEDIA:/absolute/other.html',
        );

        tester.view.physicalSize = const Size(1100, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          await tester.pumpWidget(const SizedBox.shrink());
          chat.dispose();
          gateway.dispose();
          await tester.pump(const Duration(seconds: 21));
        });

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(chat: chat),
          ),
        );
        await tester.pump();
        expect(gateway.fileRequests, isEmpty);

        // Agent Browser is OFF; preview.open with host HTML path still renders.
        expect(AgentBrowserPlatform.enabledNotifier.value, isFalse);
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-own',
            data: const {
              'url': '/absolute/template.html',
              'label': 'Invoice Template',
            },
          ),
        );
        await _pumpFrames(tester);

        expect(gateway.fileRequests, hasLength(1));
        final req = gateway.fileRequests.single;
        expect(req.uri.scheme, 'https');
        expect(req.uri.host, 'hermes.example');
        expect(req.uri.port, 9443);
        expect(req.uri.path, '/prefix/api/fs/download');
        expect(req.uri.queryParameters['path'], '/absolute/template.html');
        expect(req.uri.queryParameters['profile'], 'work');
        expect(req.uri.queryParameters['session_id'], 'stored-own');
        expect(req.headers['X-Hermes-Session-Token'], 'deploy-tok');
        expect(req.headers['X-Custom-Header'], 'custom-val');
        expect(req.client.closed, isTrue);

        // Visible rendered sandbox HTML pane; no error notice, no live Agent Browser.
        expect(
          find.byKey(const ValueKey('gateway-html-preview-pane')),
          findsOneWidget,
        );
        expect(find.text('Invoice Template'), findsOneWidget);
        expect(find.text('/absolute/template.html'), findsOneWidget);
        expect(find.byType(SandboxHtmlDocumentView), findsOneWidget);
        final docView = tester.widget<SandboxHtmlDocumentView>(
          find.byType(SandboxHtmlDocumentView),
        );
        expect(docView.document.renderHtml, contains('Invoice #42'));
        expect(docView.document.renderHtml, contains("default-src 'none'"));
        expect(docView.document.renderHtml, contains("connect-src 'none'"));
        expect(docView.document.renderHtml, contains('dataset.ready'));
        expect(docView.document.renderHtml, isNot(contains('<iframe')));
        expect(docView.document.renderHtml, isNot(contains('remote.js')));
        expect(chat.agentBrowser.isOpen, isFalse);
        expect(chat.agentBrowserConsentPrompt, isNull);
        expect(fakeEngine.loadedUrls, isEmpty);
        expect(find.textContaining('Ares can only open web pages'), findsNothing);

        // Source toggle exposes exact source without re-downloading.
        await tester.tap(find.byKey(const Key('html-preview-source-toggle')));
        await _pumpFrames(tester);
        expect(find.byKey(const Key('html-preview-source')), findsOneWidget);
        expect(gateway.fileRequests, hasLength(1));

        // preview.act and preview.read refuse honestly rather than faking success.
        final answers = <Map<String, dynamic>>[];
        final failures = <({int code, String message})>[];
        GatewayServerRequest makeReq(String method, Map<String, dynamic> p, String id) =>
            GatewayServerRequest.forTesting(
              id: id,
              method: method,
              params: {'session_id': 'rt-own', ...p},
              respond: (r) {
                answers.add(Map.of(r));
                return true;
              },
              fail: (code, message) {
                failures.add((code: code, message: message));
                return true;
              },
            );

        gateway.debugPreviewRequest(
          makeReq('preview.act', const {'action': 'click', 'ref': 'btn-1'}, 'a1'),
        );
        gateway.debugPreviewRequest(makeReq('preview.read', const {}, 'r1'));
        await tester.pump();
        expect(failures, isEmpty);
        expect(answers, hasLength(2));
        for (final ans in answers) {
          final decoded = jsonDecode(ans['value'] as String) as Map<String, dynamic>;
          expect(decoded['success'], isFalse);
          expect(decoded['error'], 'local_html_preview_unsupported');
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'preserves exact encoded/Windows/home/file/relative paths, rejects unbound relative path, and supports same-path refresh + reload button',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        var version = 1;
        final gateway = _PreviewTestGateway(
          _scopedConnection(),
          onFileRequest: (req, _) async => _htmlResponse(
            '<h1>Render v$version for ${req.url.queryParameters['path']}</h1>',
          ),
        );
        final chat = NgChatController(
          gateway,
          sessionId: 'stored-42',
          title: 'Paths Chat',
        )..runtimeId = 'rt-42';

        tester.view.physicalSize = const Size(1100, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          await tester.pumpWidget(const SizedBox.shrink());
          chat.dispose();
          gateway.dispose();
          await tester.pump(const Duration(seconds: 21));
        });

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(chat: chat),
          ),
        );
        await tester.pump();

        // 1. Literal percent-encoded POSIX path preserved verbatim.
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-42',
            data: const {'url': '/tmp/report%20100%25.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(
          gateway.fileRequests.last.uri.queryParameters['path'],
          '/tmp/report%20100%25.html',
        );
        expect(find.textContaining('Render v1'), findsOneWidget);

        // Toggle Source ON, then emit same-path preview.open for regenerated v2.
        await tester.tap(find.byKey(const Key('html-preview-source-toggle')));
        await _pumpFrames(tester);
        expect(find.byKey(const Key('html-preview-source')), findsOneWidget);

        version = 2;
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-42',
            data: const {'url': '/tmp/report%20100%25.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(find.byKey(const Key('html-preview-source')), findsNothing);
        expect(find.textContaining('Render v2'), findsOneWidget);

        // Tap Reload button for v3.
        version = 3;
        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-reload')));
        await _pumpFrames(tester);
        expect(find.textContaining('Render v3'), findsOneWidget);

        // 2. Home-relative, Windows, file URI, and session-relative paths.
        final cases = <(String raw, String expectedPath)>[
          ('~/reports/card.htm', '~/reports/card.htm'),
          (r'C:\Users\me\out.html', r'C:\Users\me\out.html'),
          ('file:///tmp/my%20card.html', '/tmp/my card.html'),
          ('./template.html', './template.html'),
          ('out/template.html', 'out/template.html'),
          ('template.html', 'template.html'),
        ];
        for (final entry in cases) {
          gateway.debugEmit(
            StreamEvent(
              type: 'preview.open',
              sessionId: 'rt-42',
              data: {'url': entry.$1},
            ),
          );
          await _pumpFrames(tester);
          expect(
            gateway.fileRequests.last.uri.queryParameters['path'],
            entry.$2,
            reason: entry.$1,
          );
          expect(
            gateway.fileRequests.last.uri.queryParameters['session_id'],
            'stored-42',
            reason: entry.$1,
          );
        }

        // 3. Relative path without a bound storedId refuses cleanly without HTTP.
        final beforeCount = gateway.fileRequests.length;
        final unbound = NgChatController(gateway, title: 'Unbound')
          ..runtimeId = 'rt-unbound';
        addTearDown(unbound.dispose);
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-unbound',
            data: const {'url': 'template.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(gateway.fileRequests.length, beforeCount);
        expect(unbound.gatewayHtmlPreview.isOpen, isFalse);
        expect(unbound.agentBrowser.isOpen, isFalse);
        expect(unbound.agentBrowserConsentPrompt, isNull);
      },
    );

    testWidgets(
      'surfaces retryable localized denied, missing, oversize (streaming & Content-Length), and unreadable errors',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        var mode = 'denied';
        final gateway = _PreviewTestGateway(
          _scopedConnection(),
          onFileRequest: (_, _) async {
            switch (mode) {
              case 'denied':
                return _htmlResponse('forbidden', statusCode: 403);
              case 'missing':
                return _htmlResponse('not found', statusCode: 404);
              case 'oversize_stream':
                // Chunked stream exceeding 256 KiB with absent Content-Length.
                final chunk = Uint8List.fromList(List<int>.filled(64 * 1024, 65));
                return http.StreamedResponse(
                  Stream<List<int>>.fromIterable([chunk, chunk, chunk, chunk, chunk]),
                  200,
                  contentLength: null,
                );
              case 'oversize_header':
                return http.StreamedResponse(
                  const Stream<List<int>>.empty(),
                  200,
                  contentLength: maxGatewayHtmlPreviewBytes + 1,
                );
              case 'binary':
                return http.StreamedResponse(
                  Stream<List<int>>.value(const [0, 1, 2, 3, 0]),
                  200,
                  contentLength: 5,
                );
              default:
                return _htmlResponse('<h1>Recovered Template</h1>');
            }
          },
        );
        final chat = NgChatController(
          gateway,
          sessionId: 'stored-err',
          title: 'Errors Chat',
        )..runtimeId = 'rt-err';

        tester.view.physicalSize = const Size(1100, 760);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          await tester.pumpWidget(const SizedBox.shrink());
          chat.dispose();
          gateway.dispose();
          await tester.pump(const Duration(seconds: 21));
        });

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(chat: chat),
          ),
        );
        await tester.pump();

        // 403 Denied
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-err',
            data: const {'url': '/srv/report.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(
          find.byKey(const ValueKey('gateway-html-preview-error')),
          findsOneWidget,
        );
        expect(find.text('Not authorized to download this file.'), findsOneWidget);

        // 404 Missing via Retry
        mode = 'missing';
        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-retry')));
        await _pumpFrames(tester);
        expect(find.text('File not found on the gateway.'), findsOneWidget);

        // Streaming oversize (absent Content-Length) via Retry
        mode = 'oversize_stream';
        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-retry')));
        await _pumpFrames(tester);
        expect(
          find.text('This artefact is too long to show as a page here.'),
          findsOneWidget,
        );

        // Header oversize via Retry
        mode = 'oversize_header';
        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-retry')));
        await _pumpFrames(tester);
        expect(
          find.text('This artefact is too long to show as a page here.'),
          findsOneWidget,
        );

        // Binary/unreadable via Retry
        mode = 'binary';
        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-retry')));
        await _pumpFrames(tester);
        expect(find.text('The page could not be read.'), findsOneWidget);

        // Recovery via Retry
        mode = 'ok';
        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-retry')));
        await _pumpFrames(tester);
        expect(find.byType(SandboxHtmlDocumentView), findsOneWidget);
        expect(find.textContaining('Recovered Template'), findsOneWidget);
      },
    );

    testWidgets(
      'preserves web URL consent/opening, blocks unsafe schemes, supports Linux local HTML, blocks parked AAOS, and collapses cleanly on narrow/RTL/2x screens',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        final gateway = _PreviewTestGateway(
          _scopedConnection(),
          onFileRequest: (_, _) async => _htmlResponse('<h1>Template Body</h1>'),
        );
        final chat = NgChatController(
          gateway,
          sessionId: 'stored-ui',
          title: 'UI Chat',
        )..runtimeId = 'rt-ui';

        tester.view.physicalSize = const Size(390, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() async {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          await tester.pumpWidget(const SizedBox.shrink());
          chat.dispose();
          gateway.dispose();
          await tester.pump(const Duration(seconds: 21));
        });

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            size: const Size(390, 780),
            child: NgChatView(chat: chat),
          ),
        );
        await tester.pump();

        // 1. Unsafe schemes never trigger fs/download or open preview.
        for (final bad in [
          'javascript:alert(1)//a.html',
          'data:text/html,/tmp/a.html',
          'intent://foo/a.html',
          'hermes://open/a.html',
          'file://evil.example/tmp/a.html',
          'file:///etc/passwd',
          '/etc/hosts',
        ]) {
          gateway.debugEmit(
            StreamEvent(
              type: 'preview.open',
              sessionId: 'rt-ui',
              data: {'url': bad},
            ),
          );
          await tester.pump();
          expect(gateway.fileRequests, isEmpty, reason: bad);
          expect(chat.gatewayHtmlPreview.isOpen, isFalse, reason: bad);
          expect(chat.agentBrowser.isOpen, isFalse, reason: bad);
        }

        // 2. Web URL ending in .html keeps Agent Browser consent flow.
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-ui',
            data: const {'url': 'example.com/template.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(gateway.fileRequests, isEmpty);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(
          chat.agentBrowserConsentPrompt?.url,
          'https://example.com/template.html',
        );
        expect(
          find.byKey(const ValueKey('agent-browser-consent-card')),
          findsOneWidget,
        );

        // 3. Opening local HTML clears consent card and opens collapsible narrow sheet.
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-ui',
            data: const {'url': '/tmp/mobile.html', 'label': 'Mobile Card'},
          ),
        );
        await _pumpFrames(tester);
        expect(chat.agentBrowserConsentPrompt, isNull);
        expect(chat.gatewayHtmlPreview.isOpen, isTrue);
        expect(gateway.fileRequests, hasLength(1));
        expect(
          find.byKey(const ValueKey('gateway-html-preview-collapse')),
          findsOneWidget,
        );

        // Collapse to chip without re-fetching, then expand via chip.
        await tester.tap(
          find.byKey(const ValueKey('gateway-html-preview-collapse')),
        );
        await _pumpFrames(tester);
        expect(chat.gatewayHtmlPreview.sheetExpanded, isFalse);
        expect(
          find.byKey(const ValueKey('gateway-html-preview-chip')),
          findsOneWidget,
        );
        expect(gateway.fileRequests, hasLength(1));

        await tester.tap(find.byKey(const ValueKey('gateway-html-preview-chip')));
        await _pumpFrames(tester);
        expect(chat.gatewayHtmlPreview.sheetExpanded, isTrue);
        expect(gateway.fileRequests, hasLength(1));

        // 4. Linux unsupported Agent Browser still renders local HTML preview,
        //    while web URL shows Linux notice and closes local HTML preview.
        AgentBrowserPlatform.instance = AgentBrowserPlatform(
          supportedOverride: false,
          linuxOverride: true,
        );
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-ui',
            data: const {'url': '/tmp/linux.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(chat.gatewayHtmlPreview.isOpen, isTrue);
        expect(chat.gatewayHtmlPreview.path, '/tmp/linux.html');
        expect(chat.agentBrowserUnsupportedNotice, isNull);

        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-ui',
            data: const {'url': 'example.com/docs'},
          ),
        );
        await _pumpFrames(tester);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(
          chat.agentBrowserUnsupportedNotice?.url,
          'https://example.com/docs',
        );

        // 5. Parked AAOS blocks preview.open for local HTML completely.
        final reqsBeforeParked = gateway.fileRequests.length;
        AgentBrowserPlatform.instance = AgentBrowserPlatform(
          supportedOverride: false,
          parkedAutomotiveOverride: true,
        );
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-ui',
            data: const {'url': '/tmp/parked.html'},
          ),
        );
        await _pumpFrames(tester);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(gateway.fileRequests.length, reqsBeforeParked);

        // 6. Narrow 320px / 2.0x text scale / Arabic RTL renders without overflow.
        AgentBrowserPlatform.instance = AgentBrowserPlatform(
          engineFactory: () => fakeEngine,
          supportedOverride: true,
          linuxOverride: false,
          parkedAutomotiveOverride: false,
        );
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              locale: const Locale('ar'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: preferredSupportedLocales(),
              theme: nextGenTheme(Brightness.dark, NextGenLook()),
              builder: (_, inner) => NgLocalizationScope(child: inner!),
              home: Scaffold(
                body: GatewayHtmlPreviewLayout(
                  controller: chat.gatewayHtmlPreview,
                  chat: Column(
                    children: [
                      const Expanded(child: Center(child: Text('CHAT'))),
                      GatewayHtmlPreviewChip(
                        controller: chat.gatewayHtmlPreview,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-ui',
            data: const {
              'url': '/very/long/path/with/many/segments/template_preview.html',
              'label': 'Very Long Localized Template Heading',
            },
          ),
        );
        await _pumpFrames(tester);
        expect(tester.takeException(), isNull);
        chat.gatewayHtmlPreview.setSheetExpanded(false);
        await _pumpFrames(tester);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('GatewayHtmlPreviewController race fences and cancellation', () {
    test(
      'close while held cancels client and discards late response; non-matching close keeps download alive',
      () async {
        final hold = Completer<http.StreamedResponse>();
        final gateway = _PreviewTestGateway(
          _scopedConnection(id: 'race-close'),
          onFileRequest: (_, _) => hold.future,
        );
        final chat = NgChatController(
          gateway,
          sessionId: 's-1',
          title: 'Race Close',
        )..runtimeId = 'rt-1';
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });

        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-1',
            data: const {'url': '/tmp/held.html'},
          ),
        );
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isTrue);
        expect(chat.gatewayHtmlPreview.loading, isTrue);
        expect(gateway.createdClients, hasLength(1));

        // Non-matching close target must NOT cancel or close.
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.close',
            sessionId: 'rt-1',
            data: const {'url': '/tmp/other.html'},
          ),
        );
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isTrue);
        expect(gateway.createdClients.single.closed, isFalse);

        // Matching file:// URI close target cancels active client immediately.
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.close',
            sessionId: 'rt-1',
            data: const {'url': 'file:///tmp/held.html'},
          ),
        );
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(gateway.createdClients.single.closed, isTrue);

        // Late completion is ignored and never re-opens or populates HTML.
        hold.complete(_htmlResponse('<h1>Stale Held</h1>'));
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(chat.gatewayHtmlPreview.htmlText, isNull);
      },
    );

    test(
      'replacement while held closes old client and ignores late old response',
      () async {
        final firstHold = Completer<http.StreamedResponse>();
        final secondHold = Completer<http.StreamedResponse>();
        var count = 0;
        final gateway = _PreviewTestGateway(
          _scopedConnection(id: 'race-replace'),
          onFileRequest: (_, _) => (++count == 1) ? firstHold.future : secondHold.future,
        );
        final chat = NgChatController(
          gateway,
          sessionId: 's-rep',
          title: 'Replace',
        )..runtimeId = 'rt-rep';
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });

        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-rep',
            data: const {'url': '/tmp/first.html'},
          ),
        );
        await _settleAsync();
        expect(gateway.createdClients, hasLength(1));

        // Replace with second.html before first finishes.
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-rep',
            data: const {'url': '/tmp/second.html'},
          ),
        );
        await _settleAsync();
        expect(gateway.createdClients, hasLength(2));
        expect(gateway.createdClients[0].closed, isTrue);

        secondHold.complete(_htmlResponse('<h1>Second</h1>'));
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.path, '/tmp/second.html');
        expect(chat.gatewayHtmlPreview.htmlText, '<h1>Second</h1>');

        // First finishes late -> must NOT clobber Second.
        firstHold.complete(_htmlResponse('<h1>First</h1>'));
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.path, '/tmp/second.html');
        expect(chat.gatewayHtmlPreview.htmlText, '<h1>Second</h1>');
      },
    );

    test(
      'disposal while held closes client and suppresses late notification',
      () async {
        final hold = Completer<http.StreamedResponse>();
        final gateway = _PreviewTestGateway(
          _scopedConnection(id: 'race-dispose'),
          onFileRequest: (_, _) => hold.future,
        );
        final chat = NgChatController(
          gateway,
          sessionId: 's-disp',
          title: 'Dispose',
        )..runtimeId = 'rt-disp';
        addTearDown(gateway.dispose);

        var notifications = 0;
        chat.gatewayHtmlPreview.addListener(() => notifications++);

        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-disp',
            data: const {'url': '/tmp/disposed.html'},
          ),
        );
        await _settleAsync();
        final beforeDispose = notifications;
        expect(gateway.createdClients.single.closed, isFalse);

        chat.dispose();
        expect(gateway.createdClients.single.closed, isTrue);

        hold.complete(_htmlResponse('<h1>Late After Dispose</h1>'));
        await _settleAsync();
        expect(notifications, beforeDispose);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
      },
    );

    test(
      'account mutation ABA while held cancels client and discards stale response',
      () async {
        final hold = Completer<http.StreamedResponse>();
        const connId = 'race-account-aba';
        final gateway = _PreviewTestGateway(
          _scopedConnection(id: connId),
          onFileRequest: (_, _) => hold.future,
        );
        final chat = NgChatController(
          gateway,
          sessionId: 's-aba',
          title: 'Account ABA',
        )..runtimeId = 'rt-aba';
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });

        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-aba',
            data: const {'url': '/tmp/account.html'},
          ),
        );
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isTrue);
        expect(gateway.createdClients.single.closed, isFalse);

        // Simulate A -> B -> A account mutation completing on the same connection id.
        final lease = ConnectionMutationBarrier.begin([connId]);
        lease.release();
        await _settleAsync();

        expect(gateway.createdClients.single.closed, isTrue);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);

        hold.complete(_htmlResponse('<h1>Stale Account A</h1>'));
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(chat.gatewayHtmlPreview.htmlText, isNull);
      },
    );

    test(
      'session and runtime ABA rebinding while held cancels client and discards stale response',
      () async {
        final hold1 = Completer<http.StreamedResponse>();
        final hold2 = Completer<http.StreamedResponse>();
        var callIndex = 0;
        final gateway = _PreviewTestGateway(
          _scopedConnection(id: 'race-session-aba'),
          onFileRequest: (_, _) => (++callIndex == 1) ? hold1.future : hold2.future,
        );
        final chat = NgChatController(
          gateway,
          sessionId: 'stored-A',
          title: 'Session ABA',
        )..runtimeId = 'rt-A';
        addTearDown(() {
          chat.dispose();
          gateway.dispose();
        });

        // 1. Runtime ABA: rt-A -> rt-B -> rt-A
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-A',
            data: const {'url': '/tmp/runtime-aba.html'},
          ),
        );
        await _settleAsync();
        expect(gateway.createdClients[0].closed, isFalse);

        chat.runtimeId = 'rt-B';
        chat.runtimeId = 'rt-A';
        await _settleAsync();

        expect(gateway.createdClients[0].closed, isTrue);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);

        hold1.complete(_htmlResponse('<h1>Stale Runtime ABA</h1>'));
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(chat.gatewayHtmlPreview.htmlText, isNull);

        // 2. Stored session ABA: stored-A -> stored-B -> stored-A
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-A',
            data: const {'url': '/tmp/stored-aba.html'},
          ),
        );
        await _settleAsync();
        expect(gateway.createdClients[1].closed, isFalse);

        chat.storedId = 'stored-B';
        chat.storedId = 'stored-A';
        await _settleAsync();

        expect(gateway.createdClients[1].closed, isTrue);
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);

        hold2.complete(_htmlResponse('<h1>Stale Stored ABA</h1>'));
        await _settleAsync();
        expect(chat.gatewayHtmlPreview.isOpen, isFalse);
        expect(chat.gatewayHtmlPreview.htmlText, isNull);
      },
    );
  });
}
