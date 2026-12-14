// Transport backpressure with a deliberately paused consumer, no network.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:http/http.dart' as http;

class _PausedClient extends http.BaseClient {
  final paused = Completer<void>();
  final release = Completer<void>();
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final finished = Completer<void>();
    late StreamSubscription<List<int>> subscription;
    subscription = request.finalize().listen(
      (_) {
        if (!paused.isCompleted) {
          subscription.pause();
          paused.complete();
        }
      },
      onDone: finished.complete,
      onError: finished.completeError,
    );
    await release.future;
    subscription.resume();
    await finished.future;
    return http.StreamedResponse(
      Stream.value(utf8.encode('{"attachment":{"id":221}}')),
      200,
    );
  }
}

void main() {
  test('paused upload consumer bounds production of file chunks', () async {
    final client = _PausedClient();
    final dashboard = DashboardClient(
      host: 'fixture.example',
      port: 443,
      useHttps: true,
      deploymentToken: 'fixture-only-token',
      httpClient: client,
    );
    addTearDown(dashboard.close);
    var produced = 0;
    final buffer = Uint8List(64 * 1024);
    Stream<List<int>> payload() async* {
      for (var i = 0; i < 64; i++) {
        produced++;
        yield buffer;
      }
    }

    final upload = dashboard.uploadKanbanAttachmentStream(
      taskId: 't_fixture',
      filename: 'fixture.bin',
      stream: payload(),
      length: 64 * buffer.length,
      check: () {},
    );
    await client.paused.future;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final whilePaused = produced;
    client.release.complete();
    await upload;
    expect(
      whilePaused,
      lessThanOrEqualTo(2),
      reason: 'A paused socket must not queue the whole attachment in RAM',
    );
    expect(produced, 64);
  });
}
