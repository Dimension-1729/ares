import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/desktop/screen_capture.dart';
import 'package:hermes_android/core/services/attachment_controller.dart';
import 'package:hermes_android/core/services/attachment_document_service.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_files_client.dart';
import 'package:hermes_android/core/utils/media_tags.dart';
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

class _CountingUploadClient extends http.BaseClient {
  int requestCount = 0;
  Uri? lastUrl;
  Map<String, String> lastHeaders = const {};
  int? lastDeclaredLength;
  int countedWireBytes = 0;
  String headSample = '';
  String tailSample = '';
  int responseStatus = 200;
  String responseBody = jsonEncode({
    'attachment': {
      'id': 221,
      'filename': 'Enyo-0.1.0-2035-f611a0e-arm64.apk',
      'size': 256 * 1024 * 1024,
      'uploaded_by': 'ares',
    },
  });

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    lastUrl = request.url;
    lastHeaders = Map<String, String>.from(request.headers);
    lastDeclaredLength = request.contentLength;
    expect(request.followRedirects, isFalse);

    final headBuf = <int>[];
    final tailBuf = <int>[];
    var total = 0;
    await for (final chunk in request.finalize()) {
      total += chunk.length;
      if (headBuf.length < 512) {
        final take = (512 - headBuf.length).clamp(0, chunk.length);
        headBuf.addAll(chunk.sublist(0, take));
      }
      if (chunk.length >= 256) {
        tailBuf
          ..clear()
          ..addAll(chunk.sublist(chunk.length - 256));
      } else {
        tailBuf.addAll(chunk);
        if (tailBuf.length > 256) {
          tailBuf.removeRange(0, tailBuf.length - 256);
        }
      }
    }
    countedWireBytes = total;
    headSample = latin1.decode(headBuf, allowInvalid: true);
    tailSample = latin1.decode(tailBuf, allowInvalid: true);
    return http.StreamedResponse(
      Stream.value(utf8.encode(responseBody)),
      responseStatus,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _StreamProbeClient extends http.BaseClient {
  _StreamProbeClient(this.handler);
  final Future<http.StreamedResponse> Function(http.BaseRequest) handler;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handler(request);
}

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('ares-stream-proof-');
    PathProviderPlatform.instance = _TestPaths(temp.path);
  });

  tearDown(() async {
    try {
      await temp.delete(recursive: true);
    } on FileSystemException {
      // Already cleaned up.
    }
  });

  test('preserves 25 MiB preview/decode/capture budgets and 1 GiB download / 256 MiB upload ceilings', () {
    expect(maxAttachmentDownloadBytes, 25 * 1024 * 1024);
    expect(maxLargeAttachmentBytes, 1024 * 1024 * 1024);
    expect(maxKanbanAttachmentUploadBytes, 256 * 1024 * 1024);
    expect(maxKanbanAttachmentBytesUploadBytes, 25 * 1024 * 1024);
    expect(
      const AttachmentDocumentLimits().maxCompressedBytes,
      25 * 1024 * 1024,
    );
    expect(maxCaptureBytes, 25 * 1024 * 1024);
  });

  group('same-origin trusted Kanban URL guard', () {
    const base = 'https://hermes.samrusselltech.net';

    test('accepts exact origin, normalized port, valid path and scoped query', () {
      final bare = parseTrustedKanbanAttachmentUrl(
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221',
        dashboardBaseUrl: base,
        allowedProfile: 'ares',
      );
      expect(bare, isNotNull);
      expect(bare!.attachmentId, '221');
      expect(bare.profile, 'ares');
      expect(bare.board, isNull);
      expect(bare.queryParameters, {'profile': 'ares'});

      final defaultPort = parseTrustedKanbanAttachmentUrl(
        'https://hermes.samrusselltech.net:443/api/plugins/kanban/attachments/221?board=enyo&profile=ares',
        dashboardBaseUrl: base,
        allowedProfile: 'ares',
      );
      expect(defaultPort, isNotNull);
      expect(defaultPort!.board, 'enyo');
      expect(defaultPort.profile, 'ares');
    });

    test('rejects foreign origins, wrong port, scheme downgrade, IP alias, traversal, extra query, wrong profile', () {
      const rejected = [
        // Foreign host
        'https://evil.example/api/plugins/kanban/attachments/221',
        // Subdomain spoof
        'https://hermes.samrusselltech.net.evil.example/api/plugins/kanban/attachments/221',
        // Port mismatch
        'https://hermes.samrusselltech.net:8443/api/plugins/kanban/attachments/221',
        // HTTP downgrade
        'http://hermes.samrusselltech.net/api/plugins/kanban/attachments/221',
        // IP alias (never rewrite FQDN to IP)
        'https://127.0.0.1/api/plugins/kanban/attachments/221',
        // Embedded credentials
        'https://user:pass@hermes.samrusselltech.net/api/plugins/kanban/attachments/221',
        // Path traversal / encoded slash / dot segments
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/../tasks/1',
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221%2f..',
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/%2e%2e/221',
        // Non-kanban endpoint
        'https://hermes.samrusselltech.net/api/fs/download?path=/etc/passwd',
        // Non-numeric / zero attachment id
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/abc',
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/0',
        // Unknown query parameter (privacy/token leak)
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221?token=secret',
        // Duplicate query parameter
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221?board=a&board=b',
        // Out-of-scope profile
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221?profile=other',
        // Forbidden "current" alias
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221?profile=current',
        // Fragment
        'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221#frag',
      ];
      for (final url in rejected) {
        expect(
          parseTrustedKanbanAttachmentUrl(
            url,
            dashboardBaseUrl: base,
            allowedProfile: 'ares',
          ),
          isNull,
          reason: 'Expected rejection for $url',
        );
      }
    });

    test('extractTrustedKanbanAttachmentUrls skips code spans, fences, and blockquotes', () {
      const text = '''
Ready: https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221.

`https://hermes.samrusselltech.net/api/plugins/kanban/attachments/222`

> https://hermes.samrusselltech.net/api/plugins/kanban/attachments/223

```text
https://hermes.samrusselltech.net/api/plugins/kanban/attachments/224
```

[APK build](https://hermes.samrusselltech.net/api/plugins/kanban/attachments/225?board=enyo)
''';
      final extracted = extractTrustedKanbanAttachmentUrls(
        text,
        dashboardBaseUrl: base,
        allowedProfile: 'ares',
      );
      expect(extracted.map((e) => e.attachmentId).toList(), ['221', '225']);
      expect(extracted.last.label, 'APK build');
      expect(extracted.last.board, 'enyo');
    });
  });

  group('actual 32 MiB loopback streaming download proof', () {
    test('streams 32 MiB (>25 MiB) APK over loopback with stable SHA-256, Content-Disposition filename, progress, and temp cleanup', () async {
      const totalBytes = 32 * 1024 * 1024; // 32 MiB (> 25 MiB preview cap)
      const chunkBytes = 64 * 1024; // 64 KiB chunks
      const chunkCount = totalBytes ~/ chunkBytes;

      // Deterministic 64 KiB chunk pattern + precomputed SHA-256 without holding 32 MiB in RAM.
      final pattern = Uint8List(chunkBytes);
      for (var i = 0; i < chunkBytes; i++) {
        pattern[i] = (i * 31 + 17) & 0xff;
      }
      final expectedHashSink = AccumulatorSink<Digest>();
      final expectedHasher = sha256.startChunkedConversion(expectedHashSink);
      for (var c = 0; c < chunkCount; c++) {
        expectedHasher.add(pattern);
      }
      expectedHasher.close();
      final expectedSha256 = expectedHashSink.events.single.toString();

      final observedAuthHeaders = <String?>[];
      final observedQueries = <Map<String, String>>[];
      var requestCount = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        requestCount++;
        observedAuthHeaders.add(req.headers.value('x-hermes-session-token'));
        observedQueries.add(req.uri.queryParameters);
        if (req.uri.path == '/api/plugins/kanban/attachments/221') {
          req.response.headers.set(
            'content-disposition',
            'attachment; filename="Enyo-0.1.0-2035-f611a0e-arm64.apk"',
          );
          req.response.contentLength = totalBytes;
          try {
            for (var c = 0; c < chunkCount; c++) {
              req.response.add(pattern);
              if (c % 64 == 0) await req.response.flush();
            }
            await req.response.close();
          } on SocketException {
            // Expected when 25 MiB preview probe aborts after reading headers.
          }
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final kanbanUrl =
          'http://127.0.0.1:${server.port}/api/plugins/kanban/attachments/221';
      final progressEvents = <(int, int?)>[];
      File? savedFile;
      String? savedFilename;
      String? actualSha256;
      int? actualSize;

      final controller = AttachmentController(
        ref: MediaTagRef(
          path: kanbanUrl,
          suggestedFilename: 'Kanban attachment #221',
        ),
        filesClient: () => RemoteFilesClient(
          dashboard: DashboardClient(
            host: '127.0.0.1',
            port: server.port,
            deploymentToken: 'test-session-token',
          ),
          profile: 'ares',
          maxDownloadBytes: maxAttachmentDownloadBytes,
        ),
        fileSaveHandler: ({required file, required ref}) async {
          savedFile = file;
          savedFilename = ref.filename;
          actualSize = await file.length();
          final digest = await sha256.bind(file.openRead()).first;
          actualSha256 = digest.toString();
          return 'content://saved/${ref.filename}';
        },
      );
      controller.addListener(() {
        if (controller.streamingLarge && controller.largeReceived != null) {
          progressEvents.add((
            controller.largeReceived!,
            controller.largeProgress == null ? null : totalBytes,
          ));
        }
      });

      // Preview probe enforces 25 MiB budget and refuses in-memory buffering.
      final previewBytes = await controller.ensureBytes();
      expect(previewBytes, isNull);
      expect(controller.feedback, AttachmentFeedback.downloadedTooLarge);

      // Save streams the full 32 MiB to an owned temp File without whole-RAM buffering.
      await controller.save(dialogTitle: 'Save APK');
      expect(controller.feedback, AttachmentFeedback.saved);
      expect(savedFilename, 'Enyo-0.1.0-2035-f611a0e-arm64.apk');
      expect(controller.effectiveFilename, 'Enyo-0.1.0-2035-f611a0e-arm64.apk');
      expect(actualSize, totalBytes);
      expect(actualSha256, expectedSha256);
      expect(savedFile!.path, endsWith('Enyo-0.1.0-2035-f611a0e-arm64.apk'));
      expect(requestCount, 2); // 1 rejected preview probe + 1 streamed download
      expect(observedAuthHeaders, everyElement('test-session-token'));
      expect(observedQueries.last, {'profile': 'ares'});
      expect(progressEvents, isNotEmpty);

      // Share reuses the already-streamed file without re-downloading.
      String? sharedName;
      final shareController = AttachmentController(
        ref: MediaTagRef(path: kanbanUrl, suggestedFilename: 'Kanban attachment #221'),
        filesClient: () => RemoteFilesClient(
          dashboard: DashboardClient(
            host: '127.0.0.1',
            port: server.port,
            deploymentToken: 'test-session-token',
          ),
          profile: 'ares',
          maxDownloadBytes: maxAttachmentDownloadBytes,
        ),
        fileShareHandler: ({required file, required ref, required isCurrent}) async {
          expect(isCurrent(), isTrue);
          sharedName = ref.filename;
          expect(await file.length(), totalBytes);
        },
      );
      await shareController.share();
      expect(sharedName, 'Enyo-0.1.0-2035-f611a0e-arm64.apk');
      shareController.dispose();

      // Dispose cleans up the owned temp directory.
      controller.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await savedFile!.exists(), isFalse);
    });

    test('unknown-length oversize stream cuts off and removes partial file; cancellation removes partial file', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final chunk = Uint8List(32 * 1024);
      server.listen((req) async {
        // Chunked transfer (contentLength = -1 / unknown).
        req.response.bufferOutput = false;
        try {
          for (var i = 0; i < 40; i++) {
            req.response.add(chunk);
            await req.response.flush();
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          await req.response.close();
        } on SocketException {
          // Client cancelled/cutoff.
        }
      });

      final dashboard = DashboardClient(
        host: '127.0.0.1',
        port: server.port,
        proxied: true,
      );
      addTearDown(dashboard.close);

      // Unknown-length oversize cutoff (cap 100 KiB while server tries to send 1.28 MiB).
      final oversizeFile = File('${temp.path}/unknown-oversize.bin');
      await expectLater(
        dashboard.apiDownloadToFile(
          'fs/download',
          oversizeFile,
          queryParameters: {'path': '/stream'},
          maxBytes: 100 * 1024,
        ),
        throwsA(isA<DownloadSizeLimitException>()),
      );
      expect(await oversizeFile.exists(), isFalse);

      // Mid-stream cancellation cleans up partial file.
      final cancelFile = File('${temp.path}/cancelled.bin');
      var chunksSeen = 0;
      await expectLater(
        dashboard.apiDownloadToFile(
          'fs/download',
          cancelFile,
          queryParameters: {'path': '/stream'},
          maxBytes: 10 * 1024 * 1024,
          isCancelled: () => chunksSeen >= 2,
          onProgress: (_, _) => chunksSeen++,
        ),
        throwsStateError,
      );
      expect(await cancelFile.exists(), isFalse);
    });

    test('same-origin redirect never forwards dashboard auth to external origin; foreign HTTPS never receives auth', () async {
      final externalHits = <http.BaseRequest>[];
      final dashboardHits = <http.BaseRequest>[];

      final dashboard = DashboardClient(
        host: 'hermes.samrusselltech.net',
        port: 443,
        useHttps: true,
        deploymentToken: 'super-secret-token',
        httpClient: _StreamProbeClient((req) async {
          dashboardHits.add(req);
          expect(req.followRedirects, isFalse);
          expect(req.headers['X-Hermes-Session-Token'], 'super-secret-token');
          return http.StreamedResponse(
            const Stream.empty(),
            302,
            headers: {'location': 'https://evil.example/steal'},
          );
        }),
      );
      final foreignClient = _StreamProbeClient((req) async {
        externalHits.add(req);
        expect(req.headers, isEmpty);
        return http.StreamedResponse(
          Stream.value(utf8.encode('public-bytes')),
          200,
          headers: {'content-disposition': 'attachment; filename="public.bin"'},
        );
      });
      final files = RemoteFilesClient(
        dashboard: dashboard,
        profile: 'ares',
        urlHttpClient: foreignClient,
      );
      addTearDown(files.close);

      // Redirect from same-origin Kanban URL fails closed with DashboardHttpException(302).
      final redirectTarget = File('${temp.path}/redirect.bin');
      await expectLater(
        files.downloadToFile(
          'https://hermes.samrusselltech.net/api/plugins/kanban/attachments/221',
          redirectTarget,
        ),
        throwsA(
          isA<DashboardHttpException>().having((e) => e.statusCode, 'code', 302),
        ),
      );
      expect(dashboardHits, hasLength(1));
      expect(externalHits, isEmpty);
      expect(await redirectTarget.exists(), isFalse);

      // Foreign HTTPS URL streams via separate unauthenticated client with ZERO auth headers.
      final foreignTarget = File('${temp.path}/foreign.bin');
      final foreignName = await files.downloadToFile(
        'https://cdn.example/releases/app.apk',
        foreignTarget,
      );
      expect(foreignName, 'public.bin');
      expect(await foreignTarget.readAsString(), 'public-bytes');
      expect(externalHits, hasLength(1));
      expect(externalHits.single.headers, isEmpty);
    });
  });

  group('256 MiB Kanban streaming upload boundary', () {
    test('streams exact 256 MiB via counting sink without allocating 256 MiB in RAM', () async {
      const targetSize = 256 * 1024 * 1024; // 256 MiB
      const chunkSize = 1024 * 1024; // 1 MiB reused buffer
      final reusableChunk = Uint8List(chunkSize);
      final countingClient = _CountingUploadClient();
      final dashboard = DashboardClient(
        host: 'hermes.samrusselltech.net',
        port: 443,
        useHttps: true,
        deploymentToken: 'upload-token',
        gatewayProfile: 'ares',
        httpClient: countingClient,
      );
      addTearDown(dashboard.close);

      Stream<List<int>> simulated256MiB() async* {
        for (var i = 0; i < targetSize ~/ chunkSize; i++) {
          yield reusableChunk;
        }
      }

      var lastSent = 0;
      final receipt = await dashboard.uploadKanbanAttachmentStream(
        taskId: 't_f24fcada',
        board: 'enyo',
        filename: 'Enyo-0.1.0-2035-f611a0e-arm64.apk',
        stream: simulated256MiB(),
        length: targetSize,
        mimeType: 'application/vnd.android.package-archive',
        onProgress: (sent, total) {
          expect(total, targetSize);
          lastSent = sent;
        },
        check: () {},
      );

      expect(countingClient.requestCount, 1);
      expect(
        countingClient.lastUrl.toString(),
        'https://hermes.samrusselltech.net/api/plugins/kanban/tasks/t_f24fcada/attachments?profile=ares&board=enyo',
      );
      expect(countingClient.lastHeaders['X-Hermes-Session-Token'], 'upload-token');
      expect(countingClient.lastDeclaredLength, countingClient.countedWireBytes);
      expect(countingClient.countedWireBytes, greaterThan(targetSize));
      expect(countingClient.countedWireBytes, lessThan(targetSize + 1024));
      expect(countingClient.headSample, contains('name="uploaded_by"\r\n\r\nares\r\n'));
      expect(
        countingClient.headSample,
        contains('filename="Enyo-0.1.0-2035-f611a0e-arm64.apk"'),
      );
      expect(countingClient.tailSample, endsWith('--\r\n'));
      expect(lastSent, targetSize);
      expect((receipt['attachment'] as Map)['id'], 221);
    });

    test('rejects over 256 MiB before acquiring auth or sending any HTTP request', () async {
      final countingClient = _CountingUploadClient();
      final dashboard = DashboardClient(
        host: 'hermes.samrusselltech.net',
        port: 443,
        useHttps: true,
        deploymentToken: 'upload-token',
        gatewayProfile: 'ares',
        httpClient: countingClient,
      );
      addTearDown(dashboard.close);

      await expectLater(
        dashboard.uploadKanbanAttachmentStream(
          taskId: 't_f24fcada',
          filename: 'too-big.bin',
          stream: const Stream.empty(),
          length: maxKanbanAttachmentUploadBytes + 1,
          check: () {},
        ),
        throwsA(isA<KanbanAttachmentTooLargeException>()),
      );
      expect(countingClient.requestCount, 0);
    });

    test('surfaces server HTTP 413 honestly with backend detail', () async {
      final countingClient = _CountingUploadClient()
        ..responseStatus = 413
        ..responseBody = jsonEncode({
          'detail': 'attachment exceeds 25 MB limit',
        });
      final dashboard = DashboardClient(
        host: 'hermes.samrusselltech.net',
        port: 443,
        useHttps: true,
        deploymentToken: 'upload-token',
        gatewayProfile: 'ares',
        httpClient: countingClient,
      );
      addTearDown(dashboard.close);

      await expectLater(
        dashboard.uploadKanbanAttachmentStream(
          taskId: 't_f24fcada',
          filename: 'Enyo.apk',
          stream: Stream.value(Uint8List(1024)),
          length: 1024,
          check: () {},
        ),
        throwsA(
          isA<KanbanActionRefusedException>()
              .having((e) => e.statusCode, 'status', 413)
              .having((e) => e.detail, 'detail', 'attachment exceeds 25 MB limit'),
        ),
      );
    });

    test('real loopback multipart file upload serializes compatible form-data fields', () async {
      String? capturedPath;
      Map<String, String>? capturedQuery;
      String? capturedBody;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        capturedPath = req.uri.path;
        capturedQuery = req.uri.queryParameters;
        final bytes = await req.fold<List<int>>([], (a, b) => a..addAll(b));
        capturedBody = latin1.decode(bytes);
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'attachment': {
              'id': 222,
              'filename': 'fixture.apk',
              'size': 16,
              'uploaded_by': 'ares',
            },
          }),
        );
        await req.response.close();
      });

      final file = File('${temp.path}/fixture.apk');
      await file.writeAsBytes(utf8.encode('APK-TEST-PAYLOAD'));
      final dashboard = DashboardClient(
        host: '127.0.0.1',
        port: server.port,
        proxied: true,
        gatewayProfile: 'ares',
      );
      addTearDown(dashboard.close);

      final result = await dashboard.uploadKanbanAttachmentFile(
        taskId: 't_f24fcada',
        board: 'enyo',
        file: file,
        check: () {},
      );
      expect((result['attachment'] as Map)['id'], 222);
      expect(capturedPath, '/api/plugins/kanban/tasks/t_f24fcada/attachments');
      expect(capturedQuery, {'profile': 'ares', 'board': 'enyo'});
      expect(capturedBody, contains('name="uploaded_by"\r\n\r\nares\r\n'));
      expect(capturedBody, contains('filename="fixture.apk"'));
      expect(capturedBody, contains('APK-TEST-PAYLOAD'));
    });
  });
}

class AccumulatorSink<T> implements Sink<T> {
  final List<T> events = [];
  @override
  void add(T data) => events.add(data);
  @override
  void close() {}
}
