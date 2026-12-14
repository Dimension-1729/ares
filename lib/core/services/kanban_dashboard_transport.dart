part of 'connection_manager.dart';

/// Closed `/api/plugins/kanban` transport. Callers supply domain requests,
/// never raw paths, origins, arbitrary query parameters or bearer URLs.
final _kanbanBoardSlug = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');
final _kanbanTaskId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}$');
final _kanbanProfileName = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');

/// Client streaming ceiling for Kanban task attachment uploads (256 MiB).
/// Stock Hermes `hermes_cli/kanban_db.py` currently enforces a 25 MiB server
/// cap (HTTP 413); any server refusal is surfaced honestly via
/// [KanbanActionRefusedException].
const int maxKanbanAttachmentUploadBytes = 256 * 1024 * 1024;

/// In-memory `Uint8List` upload ceiling for small/web callers without file
/// streams, preventing whole-file RAM spikes.
const int maxKanbanAttachmentBytesUploadBytes = 25 * 1024 * 1024;

/// Client-side upload size rejection raised before sending auth or body bytes.
final class KanbanAttachmentTooLargeException implements FormatException {
  const KanbanAttachmentTooLargeException({
    required this.length,
    required this.maxBytes,
  });

  final int length;
  final int maxBytes;

  @override
  String get message =>
      'Attachment exceeds ${maxBytes ~/ (1024 * 1024)} MiB upload limit';

  @override
  int? get offset => null;

  @override
  Object? get source => null;

  @override
  String toString() => 'FormatException: $message';
}

/// Structured 400/409 refusal from the Kanban router (for example, moving a
/// card to `ready` while parent dependencies are still open).
final class KanbanActionRefusedException implements Exception {
  const KanbanActionRefusedException(this.statusCode, this.detail);
  final int statusCode;
  final String detail;

  @override
  String toString() =>
      detail.isEmpty ? 'HTTP $statusCode' : 'HTTP $statusCode: $detail';
}

/// Distinguishes a missing/archived board (`404` when `?board=<slug>` was set)
/// from the Kanban plugin router itself being disabled/absent.
final class KanbanBoardNotFoundException implements Exception {
  const KanbanBoardNotFoundException(this.board);
  final String board;

  @override
  String toString() => 'Kanban board not found: $board';
}

sealed class KanbanDashboardRequest {
  const KanbanDashboardRequest();
}

final class KanbanBoardsRead extends KanbanDashboardRequest {
  const KanbanBoardsRead({this.includeArchived = false});
  final bool includeArchived;
}

final class KanbanBoardCreate extends KanbanDashboardRequest {
  const KanbanBoardCreate({
    required this.slug,
    required this.name,
    this.projectId,
    this.defaultWorkdir,
  });
  final String slug;
  final String name;
  final String? projectId;
  final String? defaultWorkdir;
}

final class KanbanBoardPatch extends KanbanDashboardRequest {
  const KanbanBoardPatch({
    required this.slug,
    this.name,
    this.description,
    this.icon,
    this.color,
    this.defaultWorkdir,
    this.projectId,
  });
  final String slug;
  final String? name;
  final String? description;
  final String? icon;
  final String? color;
  final String? defaultWorkdir;
  final String? projectId;
}

final class KanbanBoardArchive extends KanbanDashboardRequest {
  const KanbanBoardArchive(this.slug);
  final String slug;
}

final class KanbanBoardExport extends KanbanDashboardRequest {
  const KanbanBoardExport({
    required this.slug,
    this.output,
    this.attachments = true,
    this.logs = false,
  });
  final String slug;
  final String? output;
  final bool attachments;
  final bool logs;
}

final class KanbanBoardImport extends KanbanDashboardRequest {
  const KanbanBoardImport({required this.archive, this.slug});
  final String archive;
  final String? slug;
}

final class KanbanBoardSnapshotRead extends KanbanDashboardRequest {
  const KanbanBoardSnapshotRead({this.board, this.includeArchived = false});
  final String? board;
  final bool includeArchived;
}

final class KanbanProfilesRead extends KanbanDashboardRequest {
  const KanbanProfilesRead();
}

final class KanbanProfilePatch extends KanbanDashboardRequest {
  const KanbanProfilePatch({required this.name, required this.description});
  final String name;
  final String description;
}

final class KanbanProfileDescribeAuto extends KanbanDashboardRequest {
  const KanbanProfileDescribeAuto(this.name);
  final String name;
}

final class KanbanProjectsRead extends KanbanDashboardRequest {
  const KanbanProjectsRead();
}

final class KanbanOrchestrationRead extends KanbanDashboardRequest {
  const KanbanOrchestrationRead();
}

final class KanbanOrchestrationSave extends KanbanDashboardRequest {
  const KanbanOrchestrationSave({
    this.orchestratorProfile,
    this.defaultAssignee,
    this.autoDecompose,
  });
  final String? orchestratorProfile;
  final String? defaultAssignee;
  final bool? autoDecompose;
}

final class KanbanDispatchNudge extends KanbanDashboardRequest {
  const KanbanDispatchNudge({this.board});
  final String? board;
}

final class KanbanTaskRead extends KanbanDashboardRequest {
  const KanbanTaskRead({required this.taskId, this.board});
  final String taskId;
  final String? board;
}

final class KanbanTaskLogRead extends KanbanDashboardRequest {
  const KanbanTaskLogRead({
    required this.taskId,
    this.board,
    this.tail = 16384,
  });
  final String taskId;
  final String? board;
  final int tail;
}

final class KanbanTaskCreate extends KanbanDashboardRequest {
  const KanbanTaskCreate({
    this.board,
    required this.title,
    this.body,
    this.assignee,
    this.tenant,
    this.priority,
    this.workspaceKind,
    this.workspacePath,
    this.parents,
    this.triage = false,
    this.skills,
    this.goalMode = false,
    this.goalMaxTurns,
    this.modelOverride,
    this.providerOverride,
    this.reasoningEffort,
    this.projectId,
  });
  final String? board;
  final String title;
  final String? body;
  final String? assignee;
  final String? tenant;
  final int? priority;
  final String? workspaceKind;
  final String? workspacePath;
  final List<String>? parents;
  final bool triage;
  final List<String>? skills;
  final bool goalMode;
  final int? goalMaxTurns;
  final String? modelOverride;
  final String? providerOverride;
  final String? reasoningEffort;
  final String? projectId;
}

final class KanbanTaskPatch extends KanbanDashboardRequest {
  const KanbanTaskPatch({
    required this.taskId,
    this.board,
    this.status,
    this.assignee,
    this.priority,
    this.title,
    this.body,
    this.result,
    this.blockReason,
    this.summary,
    this.modelOverride,
    this.providerOverride,
    this.clearModelOverride = false,
    this.reasoningEffort,
    this.clearReasoningEffort = false,
  });
  final String taskId;
  final String? board;
  final String? status;
  final String? assignee;
  final int? priority;
  final String? title;
  final String? body;
  final String? result;
  final String? blockReason;
  final String? summary;
  final String? modelOverride;
  final String? providerOverride;
  final bool clearModelOverride;
  final String? reasoningEffort;
  final bool clearReasoningEffort;
}

final class KanbanTaskDelete extends KanbanDashboardRequest {
  const KanbanTaskDelete({required this.taskId, this.board});
  final String taskId;
  final String? board;
}

final class KanbanTasksBulk extends KanbanDashboardRequest {
  const KanbanTasksBulk({
    this.board,
    required this.ids,
    this.status,
    this.assignee,
    this.priority,
    this.archive,
    this.reclaimFirst,
    this.modelOverride,
    this.providerOverride,
    this.clearModelOverride = false,
    this.reasoningEffort,
    this.clearReasoningEffort = false,
  });
  final String? board;
  final List<String> ids;
  final String? status;
  final String? assignee;
  final int? priority;
  final bool? archive;
  final bool? reclaimFirst;
  final String? modelOverride;
  final String? providerOverride;
  final bool clearModelOverride;
  final String? reasoningEffort;
  final bool clearReasoningEffort;
}

final class KanbanTaskComment extends KanbanDashboardRequest {
  const KanbanTaskComment({
    required this.taskId,
    this.board,
    required this.body,
    this.author = 'ares',
  });
  final String taskId;
  final String? board;
  final String body;
  final String author;
}

final class KanbanTaskReassign extends KanbanDashboardRequest {
  const KanbanTaskReassign({
    required this.taskId,
    this.board,
    required this.profile,
    this.reclaimFirst = true,
    this.reason,
  });
  final String taskId;
  final String? board;
  final String profile;
  final bool reclaimFirst;
  final String? reason;
}

final class KanbanTaskReclaim extends KanbanDashboardRequest {
  const KanbanTaskReclaim({required this.taskId, this.board});
  final String taskId;
  final String? board;
}

final class KanbanTaskEstimateRequest extends KanbanDashboardRequest {
  const KanbanTaskEstimateRequest({required this.taskId, this.board});
  final String taskId;
  final String? board;
}

final class KanbanDraftEstimate extends KanbanDashboardRequest {
  const KanbanDraftEstimate({required this.title, this.body});
  final String title;
  final String? body;
}

final class KanbanTaskDecompose extends KanbanDashboardRequest {
  const KanbanTaskDecompose({
    required this.taskId,
    this.board,
    this.author = 'ares',
  });
  final String taskId;
  final String? board;
  final String author;
}

final class KanbanLinkAdd extends KanbanDashboardRequest {
  const KanbanLinkAdd({
    this.board,
    required this.parentId,
    required this.childId,
  });
  final String? board;
  final String parentId;
  final String childId;
}

final class KanbanLinkRemove extends KanbanDashboardRequest {
  const KanbanLinkRemove({
    this.board,
    required this.parentId,
    required this.childId,
  });
  final String? board;
  final String parentId;
  final String childId;
}

String? _validKanbanBoard(String? slug) {
  if (slug == null || slug.isEmpty) return null;
  if (!_kanbanBoardSlug.hasMatch(slug)) {
    throw const FormatException('Invalid board slug');
  }
  return slug;
}

String _validKanbanTask(String id) {
  if (!_kanbanTaskId.hasMatch(id)) {
    throw const FormatException('Invalid task id');
  }
  return id;
}

String _validKanbanProfile(String profile) {
  if (profile == 'current' || !_kanbanProfileName.hasMatch(profile)) {
    throw const FormatException('Invalid profile id');
  }
  return profile;
}

extension KanbanDashboardTransport on DashboardClient {
  String _effectiveKanbanProfile() {
    final named = gatewayProfile;
    final profile = named == null || named.isEmpty ? 'default' : named;
    return _validKanbanProfile(profile);
  }

  Future<Object?> kanbanExchange(
    KanbanDashboardRequest spec, {
    required void Function() check,
  }) async {
    final profile = _effectiveKanbanProfile();
    final plan = _kanbanPlan(profile, spec);
    if (plan.segments.isEmpty ||
        plan.segments.first != 'plugins' ||
        plan.segments.length < 3 ||
        plan.segments[1] != 'kanban' ||
        plan.segments.any(
          (s) =>
              s.isEmpty ||
              s == '.' ||
              s == '..' ||
              RegExp(r'[/\\%?#\x00-\x1f]').hasMatch(s),
        )) {
      throw const FormatException('Invalid kanban route');
    }
    check();
    final base = Uri.parse(_baseUrl);
    final uri = base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        ...plan.segments,
      ],
      queryParameters: plan.query,
    );
    final request = http.Request(plan.method, uri)..followRedirects = false;
    if (plan.body != null) {
      request.bodyBytes = utf8.encode(jsonEncode(plan.body));
    }
    request.headers.addAll(await _authHeaders());
    if (plan.body != null) {
      request.headers['Content-Type'] = 'application/json';
    }
    check();
    final response = await _http
        .send(request)
        .timeout(ApiClient.requestTimeout);
    final bytes = BytesBuilder(copy: false);
    final maxBytes = response.statusCode == 200 ? 2 * 1024 * 1024 : 16 * 1024;
    await for (final chunk in response.stream.timeout(
      ApiClient.requestTimeout,
    )) {
      check();
      if (bytes.length + chunk.length <= maxBytes) {
        bytes.add(chunk);
      } else if (response.statusCode == 200) {
        throw const FormatException('Kanban response too large');
      }
    }
    check();
    final rawBytes = bytes.takeBytes();
    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(rawBytes));
    }
    final detail = _extractKanbanErrorDetail(rawBytes);
    if (response.statusCode == 400 || response.statusCode == 409) {
      throw KanbanActionRefusedException(response.statusCode, detail);
    }
    if (response.statusCode == 404 &&
        plan.boardScoped != null &&
        plan.boardScoped != 'default' &&
        detail.toLowerCase().contains('board')) {
      throw KanbanBoardNotFoundException(plan.boardScoped!);
    }
    throw DashboardHttpException(response.statusCode);
  }

  String _sanitizeKanbanFilename(String filename) {
    final leaf = filename
        .split(RegExp(r'[/\\]'))
        .last
        .replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '')
        .trim();
    if (leaf.isEmpty || leaf == '.' || leaf == '..') {
      throw const FormatException('Invalid attachment');
    }
    return leaf;
  }

  Uri _kanbanAttachmentUploadUri({
    required String profile,
    required String validTask,
    required String? validBoard,
  }) {
    final base = Uri.parse(_baseUrl);
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'plugins',
        'kanban',
        'tasks',
        validTask,
        'attachments',
      ],
      queryParameters: {'profile': profile, 'board': ?validBoard},
    );
  }

  Future<Map<String, dynamic>> _readKanbanAttachmentReceipt(
    http.StreamedResponse res, {
    required void Function() check,
  }) async {
    final out = BytesBuilder(copy: false);
    await for (final chunk in res.stream.timeout(ApiClient.requestTimeout)) {
      check();
      if (out.length + chunk.length > 64 * 1024) {
        throw const FormatException('Upload receipt too large');
      }
      out.add(chunk);
    }
    check();
    if (res.statusCode == 400 ||
        res.statusCode == 409 ||
        res.statusCode == 413) {
      throw KanbanActionRefusedException(
        res.statusCode,
        _extractKanbanErrorDetail(out.takeBytes()),
      );
    }
    if (res.statusCode != 200) {
      throw DashboardHttpException(res.statusCode);
    }
    final decoded = jsonDecode(utf8.decode(out.takeBytes()));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid attachment response');
    }
    return decoded;
  }

  /// Compatibility in-memory upload API for small buffers and web pickers
  /// (bounded to [maxKanbanAttachmentBytesUploadBytes]). Large native files
  /// must use [uploadKanbanAttachmentFile] or [uploadKanbanAttachmentStream].
  Future<Map<String, dynamic>> uploadKanbanAttachment({
    required String taskId,
    String? board,
    required String filename,
    required Uint8List bytes,
    String uploadedBy = 'ares',
    required void Function() check,
  }) async {
    final profile = _effectiveKanbanProfile();
    final validTask = _validKanbanTask(taskId);
    final validBoard = _validKanbanBoard(board);
    final leaf = _sanitizeKanbanFilename(filename);
    if (bytes.isEmpty) {
      throw const FormatException('Invalid attachment');
    }
    if (bytes.length > maxKanbanAttachmentBytesUploadBytes) {
      throw KanbanAttachmentTooLargeException(
        length: bytes.length,
        maxBytes: maxKanbanAttachmentBytesUploadBytes,
      );
    }
    check();
    final uri = _kanbanAttachmentUploadUri(
      profile: profile,
      validTask: validTask,
      validBoard: validBoard,
    );
    final req = http.MultipartRequest('POST', uri)
      ..followRedirects = false
      ..fields['uploaded_by'] = uploadedBy
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: leaf));
    final auth = await _authHeaders();
    auth.remove('Content-Type');
    req.headers.addAll(auth);
    check();
    final res = await _http.send(req).timeout(ApiClient.requestTimeout);
    return _readKanbanAttachmentReceipt(res, check: check);
  }

  /// Streams [file] to `/api/plugins/kanban/tasks/{taskId}/attachments` up to
  /// [maxKanbanAttachmentUploadBytes] (256 MiB) without holding the file in
  /// RAM. Rejects empty or oversized files before acquiring auth headers.
  Future<Map<String, dynamic>> uploadKanbanAttachmentFile({
    required String taskId,
    String? board,
    required File file,
    String? filename,
    String mimeType = 'application/octet-stream',
    String uploadedBy = 'ares',
    void Function(int sent, int total)? onProgress,
    required void Function() check,
  }) async {
    check();
    final length = await file.length();
    final resolvedName = filename ?? file.path.split(RegExp(r'[/\\]')).last;
    return uploadKanbanAttachmentStream(
      taskId: taskId,
      board: board,
      filename: resolvedName,
      stream: file.openRead(),
      length: length,
      mimeType: mimeType,
      uploadedBy: uploadedBy,
      onProgress: onProgress,
      check: check,
    );
  }

  /// Streams [stream] of exact byte length [length] as multipart form-data to
  /// `/api/plugins/kanban/tasks/{taskId}/attachments` without whole-file RAM
  /// buffering. Validates all arguments and the [maxKanbanAttachmentUploadBytes]
  /// ceiling BEFORE acquiring auth headers or sending any bytes.
  Future<Map<String, dynamic>> uploadKanbanAttachmentStream({
    required String taskId,
    String? board,
    required String filename,
    required Stream<List<int>> stream,
    required int length,
    String mimeType = 'application/octet-stream',
    String uploadedBy = 'ares',
    void Function(int sent, int total)? onProgress,
    required void Function() check,
  }) async {
    final profile = _effectiveKanbanProfile();
    final validTask = _validKanbanTask(taskId);
    final validBoard = _validKanbanBoard(board);
    final leaf = _sanitizeKanbanFilename(filename);
    if (length <= 0) {
      throw const FormatException('Invalid attachment');
    }
    if (length > maxKanbanAttachmentUploadBytes) {
      throw KanbanAttachmentTooLargeException(
        length: length,
        maxBytes: maxKanbanAttachmentUploadBytes,
      );
    }
    check();
    final uri = _kanbanAttachmentUploadUri(
      profile: profile,
      validTask: validTask,
      validBoard: validBoard,
    );
    final auth = Map<String, String>.of(await _authHeaders())
      ..remove('Content-Type');
    check();
    final random = Random.secure();
    final boundary =
        'ares-kb-${List.generate(16, (_) => random.nextInt(16).toRadixString(16)).join()}';
    final headerName = leaf.split('').where((c) {
      final unit = c.codeUnitAt(0);
      return unit >= 0x20 && unit <= 0x7e && c != '"' && c != r'\';
    }).join();
    final safeUploadedBy = uploadedBy.replaceAll(RegExp(r'[\r\n\x00]'), '');
    final safeMime = mimeType.replaceAll(RegExp(r'[\r\n\x00]'), '').trim();
    final head = utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="uploaded_by"\r\n\r\n'
      '$safeUploadedBy\r\n'
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="file"; '
      'filename="${headerName.isEmpty ? 'attachment' : headerName}"\r\n'
      'Content-Type: ${safeMime.isEmpty ? 'application/octet-stream' : safeMime}\r\n\r\n',
    );
    final tail = utf8.encode('\r\n--$boundary--\r\n');
    final request = http.StreamedRequest('POST', uri)
      ..followRedirects = false
      ..headers.addAll(auth)
      ..headers['Content-Type'] = 'multipart/form-data; boundary=$boundary'
      ..contentLength = head.length + length + tail.length;
    final responseFuture = _http.send(request);
    // Avoid unhandled async error if the upload stream aborts before awaiting.
    unawaited(responseFuture.then<void>((_) {}, onError: (Object _) {}));
    var sent = 0;
    Stream<List<int>> boundedBody() async* {
      await for (final chunk in stream) {
        check();
        sent += chunk.length;
        if (sent > maxKanbanAttachmentUploadBytes || sent > length) {
          throw KanbanAttachmentTooLargeException(
            length: sent,
            maxBytes: maxKanbanAttachmentUploadBytes,
          );
        }
        onProgress?.call(sent, length);
        yield chunk;
      }
      if (sent != length) {
        throw const FormatException('Attachment stream length mismatch');
      }
    }

    try {
      request.sink.add(head);
      // addStream propagates a paused HTTP consumer upstream. Calling add for
      // each file chunk instead would queue the entire file behind a slow
      // socket, defeating the disk-streaming memory budget.
      await request.sink.addStream(boundedBody());
      check();
      request.sink.add(tail);
    } finally {
      await request.sink.close();
    }
    final res = await responseFuture.timeout(const Duration(minutes: 2));
    return _readKanbanAttachmentReceipt(res, check: check);
  }

  /// Live `/api/plugins/kanban/events` stream authenticated with a single-use
  /// WebSocket ticket. Callers always keep a REST polling fallback.
  Future<WebSocket> openKanbanEventsSocket({
    String? board,
    int? since,
    required void Function() check,
  }) async {
    final profile = _effectiveKanbanProfile();
    final validBoard = _validKanbanBoard(board);
    final base = Uri.parse(_baseUrl);
    if (base.scheme != 'https' &&
        !(base.scheme == 'http' &&
            const {'127.0.0.1', '::1', 'localhost'}.contains(base.host))) {
      throw const FormatException('Unsafe kanban events origin');
    }
    check();
    final ticket = await mintWebSocketTicket();
    if (!RegExp(r'^[A-Za-z0-9_.-]{1,512}$').hasMatch(ticket)) {
      throw const FormatException('Invalid WebSocket ticket');
    }
    check();
    final uri = base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'plugins',
        'kanban',
        'events',
      ],
      queryParameters: {
        'profile': profile,
        'board': ?validBoard,
        if (since != null && since >= 0) 'since': '$since',
        'ticket': ticket,
      },
    );
    final httpClient = _TerminalUpgrade(_upgradeClient(), check);
    var opened = false;
    try {
      final socket = await WebSocket.connect(
        uri.toString(),
        customClient: httpClient,
        headers: {
          ...HermesSignInVault.instance.accessHeadersFor(uri),
          'Origin': base.origin,
        },
      ).timeout(const Duration(seconds: 10));
      opened = true;
      unawaited(socket.done.whenComplete(() => httpClient.close(force: true)));
      try {
        check();
      } catch (_) {
        unawaited(socket.close(WebSocketStatus.normalClosure));
        rethrow;
      }
      return socket;
    } finally {
      if (!opened) httpClient.close(force: true);
    }
  }

  /// Single-use `/api/display/ws` RFB upgrade for Bot Desktop (`F11`).
  /// Only `display.observe` mints [displayTicket]; no bearer or cookie is sent.
  Future<WebSocket> openBotDisplaySocket({
    required String displayTicket,
    required void Function() check,
  }) async {
    final base = Uri.parse(_baseUrl);
    if (base.scheme != 'https' &&
        !(base.scheme == 'http' &&
            const {'127.0.0.1', '::1', 'localhost'}.contains(base.host))) {
      throw const FormatException('Unsafe display origin');
    }
    if (!RegExp(r'^[A-Za-z0-9_.-]{1,512}$').hasMatch(displayTicket)) {
      throw const FormatException('Invalid display ticket');
    }
    check();
    final uri = base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'display',
        'ws',
      ],
      queryParameters: {'display_ticket': displayTicket},
    );
    final httpClient = _TerminalUpgrade(_upgradeClient(), check);
    var opened = false;
    try {
      final socket = await WebSocket.connect(
        uri.toString(),
        customClient: httpClient,
        headers: {
          ...HermesSignInVault.instance.accessHeadersFor(uri),
          'Origin': base.origin,
        },
      ).timeout(const Duration(seconds: 10));
      opened = true;
      unawaited(socket.done.whenComplete(() => httpClient.close(force: true)));
      try {
        check();
      } catch (_) {
        unawaited(socket.close(WebSocketStatus.normalClosure));
        rethrow;
      }
      return socket;
    } finally {
      if (!opened) httpClient.close(force: true);
    }
  }
}

String _extractKanbanErrorDetail(Uint8List rawBytes) {
  if (rawBytes.isEmpty) return '';
  try {
    final decoded = jsonDecode(utf8.decode(rawBytes, allowMalformed: true));
    if (decoded is Map) {
      final detail = decoded['detail'] ?? decoded['error'] ?? decoded['reason'];
      if (detail is String) {
        final clean = detail.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
        return clean.length > 240 ? '${clean.substring(0, 240)}…' : clean;
      }
    }
  } catch (_) {}
  return '';
}

({
  String method,
  List<String> segments,
  Map<String, String> query,
  Map<String, Object?>? body,
  String? boardScoped,
})
_kanbanPlan(String profile, KanbanDashboardRequest spec) {
  List<String> path(List<String> suffix) => ['plugins', 'kanban', ...suffix];

  switch (spec) {
    case KanbanBoardsRead(:final includeArchived):
      return (
        method: 'GET',
        segments: path(['boards']),
        query: {
          'profile': profile,
          if (includeArchived) 'include_archived': 'true',
        },
        body: null,
        boardScoped: null,
      );
    case KanbanBoardCreate(
      :final slug,
      :final name,
      :final projectId,
      :final defaultWorkdir,
    ):
      final validSlug = _validKanbanBoard(slug);
      final trimmedName = name.trim();
      if (validSlug == null ||
          trimmedName.isEmpty ||
          trimmedName.length > 120) {
        throw const FormatException('Invalid board create');
      }
      return (
        method: 'POST',
        segments: path(['boards']),
        query: {'profile': profile},
        body: {
          'slug': validSlug,
          'name': trimmedName,
          if (projectId != null && projectId.isNotEmpty)
            'project_id': projectId,
          if (defaultWorkdir != null && defaultWorkdir.isNotEmpty)
            'default_workdir': defaultWorkdir,
        },
        boardScoped: null,
      );
    case KanbanBoardPatch(
      :final slug,
      :final name,
      :final description,
      :final icon,
      :final color,
      :final defaultWorkdir,
      :final projectId,
    ):
      final validSlug = _validKanbanBoard(slug);
      if (validSlug == null) throw const FormatException('Invalid board slug');
      return (
        method: 'PATCH',
        segments: path(['boards', validSlug]),
        query: {'profile': profile},
        body: {
          if (name != null) 'name': name.trim(),
          'description': ?description,
          'icon': ?icon,
          'color': ?color,
          'default_workdir': ?defaultWorkdir,
          'project_id': ?projectId,
        },
        boardScoped: validSlug,
      );
    case KanbanBoardArchive(:final slug):
      final validSlug = _validKanbanBoard(slug);
      if (validSlug == null || validSlug == 'default') {
        throw const FormatException('Cannot archive default board');
      }
      return (
        method: 'DELETE',
        segments: path(['boards', validSlug]),
        query: {'profile': profile},
        body: null,
        boardScoped: validSlug,
      );
    case KanbanBoardExport(
      :final slug,
      :final output,
      :final attachments,
      :final logs,
    ):
      final validSlug = _validKanbanBoard(slug);
      if (validSlug == null) throw const FormatException('Invalid board slug');
      return (
        method: 'POST',
        segments: path(['boards', validSlug, 'export']),
        query: {'profile': profile},
        body: {
          'output': output?.trim() ?? '',
          'attachments': attachments,
          'logs': logs,
        },
        boardScoped: validSlug,
      );
    case KanbanBoardImport(:final archive, :final slug):
      final trimmed = archive.trim();
      if (trimmed.isEmpty || RegExp(r'[\x00-\x1f\x7f]').hasMatch(trimmed)) {
        throw const FormatException('Invalid archive path');
      }
      final validSlug = _validKanbanBoard(slug);
      return (
        method: 'POST',
        segments: path(['boards', 'import']),
        query: {'profile': profile},
        body: {'archive': trimmed, 'slug': ?validSlug},
        boardScoped: null,
      );
    case KanbanBoardSnapshotRead(:final board, :final includeArchived):
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'GET',
        segments: path(['board']),
        query: {
          'profile': profile,
          'board': ?validBoard,
          if (includeArchived) 'include_archived': 'true',
        },
        body: null,
        boardScoped: validBoard,
      );
    case KanbanProfilesRead():
      return (
        method: 'GET',
        segments: path(['profiles']),
        query: {'profile': profile},
        body: null,
        boardScoped: null,
      );
    case KanbanProfilePatch(:final name, :final description):
      final validName = _validKanbanProfile(name);
      return (
        method: 'PATCH',
        segments: path(['profiles', validName]),
        query: {'profile': profile},
        body: {'description': description},
        boardScoped: null,
      );
    case KanbanProfileDescribeAuto(:final name):
      final validName = _validKanbanProfile(name);
      return (
        method: 'POST',
        segments: path(['profiles', validName, 'describe-auto']),
        query: {'profile': profile},
        body: {'overwrite': true},
        boardScoped: null,
      );
    case KanbanProjectsRead():
      return (
        method: 'GET',
        segments: path(['projects']),
        query: {'profile': profile},
        body: null,
        boardScoped: null,
      );
    case KanbanOrchestrationRead():
      return (
        method: 'GET',
        segments: path(['orchestration']),
        query: {'profile': profile},
        body: null,
        boardScoped: null,
      );
    case KanbanOrchestrationSave(
      :final orchestratorProfile,
      :final defaultAssignee,
      :final autoDecompose,
    ):
      if (orchestratorProfile != null &&
          orchestratorProfile.isNotEmpty &&
          _validKanbanProfile(orchestratorProfile).isEmpty) {
        throw const FormatException('Invalid orchestrator');
      }
      if (defaultAssignee != null &&
          defaultAssignee.isNotEmpty &&
          _validKanbanProfile(defaultAssignee).isEmpty) {
        throw const FormatException('Invalid default assignee');
      }
      return (
        method: 'PUT',
        segments: path(['orchestration']),
        query: {'profile': profile},
        body: {
          'orchestrator_profile': ?orchestratorProfile,
          'default_assignee': ?defaultAssignee,
          'auto_decompose': ?autoDecompose,
        },
        boardScoped: null,
      );
    case KanbanDispatchNudge(:final board):
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'POST',
        segments: path(['dispatch']),
        query: {'profile': profile, 'board': ?validBoard},
        body: const <String, Object?>{},
        boardScoped: validBoard,
      );
    case KanbanTaskRead(:final taskId, :final board):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'GET',
        segments: path(['tasks', validTask]),
        query: {'profile': profile, 'board': ?validBoard},
        body: null,
        boardScoped: validBoard,
      );
    case KanbanTaskLogRead(:final taskId, :final board, :final tail):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      final clampedTail = tail.clamp(512, 65536);
      return (
        method: 'GET',
        segments: path(['tasks', validTask, 'log']),
        query: {
          'profile': profile,
          'board': ?validBoard,
          'tail': '$clampedTail',
        },
        body: null,
        boardScoped: validBoard,
      );
    case KanbanTaskCreate(
      :final board,
      :final title,
      :final body,
      :final assignee,
      :final tenant,
      :final priority,
      :final workspaceKind,
      :final workspacePath,
      :final parents,
      :final triage,
      :final skills,
      :final goalMode,
      :final goalMaxTurns,
      :final modelOverride,
      :final providerOverride,
      :final reasoningEffort,
      :final projectId,
    ):
      final validBoard = _validKanbanBoard(board);
      final trimmedTitle = title.trim();
      if (trimmedTitle.isEmpty || trimmedTitle.length > 400) {
        throw const FormatException('Invalid task title');
      }
      if (assignee != null && assignee.isNotEmpty) {
        _validKanbanProfile(assignee);
      }
      if (workspaceKind != null &&
          !const {'scratch', 'worktree', 'dir'}.contains(workspaceKind)) {
        throw const FormatException('Invalid workspace kind');
      }
      final parentList = parents?.map(_validKanbanTask).toList();
      return (
        method: 'POST',
        segments: path(['tasks']),
        query: {'profile': profile, 'board': ?validBoard},
        body: {
          'title': trimmedTitle,
          if (body != null && body.trim().isNotEmpty) 'body': body,
          if (assignee != null && assignee.isNotEmpty) 'assignee': assignee,
          if (tenant != null && tenant.trim().isNotEmpty)
            'tenant': tenant.trim(),
          'priority': ?priority,
          'workspace_kind': ?workspaceKind,
          if (workspacePath != null && workspacePath.trim().isNotEmpty)
            'workspace_path': workspacePath.trim(),
          if (parentList != null && parentList.isNotEmpty)
            'parents': parentList,
          if (triage) 'triage': true,
          'skills': ?skills,
          if (goalMode) 'goal_mode': true,
          if (goalMaxTurns != null && goalMaxTurns > 0)
            'goal_max_turns': goalMaxTurns,
          if (modelOverride != null && modelOverride.trim().isNotEmpty)
            'model_override': modelOverride.trim(),
          if (providerOverride != null && providerOverride.trim().isNotEmpty)
            'provider_override': providerOverride.trim(),
          if (reasoningEffort != null && reasoningEffort.trim().isNotEmpty)
            'reasoning_effort': reasoningEffort.trim(),
          'project_id': ?projectId,
        },
        boardScoped: validBoard,
      );
    case KanbanTaskPatch(
      :final taskId,
      :final board,
      :final status,
      :final assignee,
      :final priority,
      :final title,
      :final body,
      :final result,
      :final blockReason,
      :final summary,
      :final modelOverride,
      :final providerOverride,
      :final clearModelOverride,
      :final reasoningEffort,
      :final clearReasoningEffort,
    ):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      if (assignee != null && assignee.isNotEmpty) {
        _validKanbanProfile(assignee);
      }
      return (
        method: 'PATCH',
        segments: path(['tasks', validTask]),
        query: {'profile': profile, 'board': ?validBoard},
        body: {
          'status': ?status,
          'assignee': ?assignee,
          'priority': ?priority,
          'title': ?title,
          'body': ?body,
          'result': ?result,
          'block_reason': ?blockReason,
          'summary': ?summary,
          'model_override': ?modelOverride,
          'provider_override': ?providerOverride,
          if (clearModelOverride) 'clear_model_override': true,
          'reasoning_effort': ?reasoningEffort,
          if (clearReasoningEffort) 'clear_reasoning_effort': true,
        },
        boardScoped: validBoard,
      );
    case KanbanTaskDelete(:final taskId, :final board):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'DELETE',
        segments: path(['tasks', validTask]),
        query: {'profile': profile, 'board': ?validBoard},
        body: null,
        boardScoped: validBoard,
      );
    case KanbanTasksBulk(
      :final board,
      :final ids,
      :final status,
      :final assignee,
      :final priority,
      :final archive,
      :final reclaimFirst,
      :final modelOverride,
      :final providerOverride,
      :final clearModelOverride,
      :final reasoningEffort,
      :final clearReasoningEffort,
    ):
      if (ids.isEmpty || ids.length > 200) {
        throw const FormatException('Invalid bulk task selection');
      }
      final validIds = ids.map(_validKanbanTask).toList();
      final validBoard = _validKanbanBoard(board);
      if (assignee != null && assignee.isNotEmpty) {
        _validKanbanProfile(assignee);
      }
      return (
        method: 'POST',
        segments: path(['tasks', 'bulk']),
        query: {'profile': profile, 'board': ?validBoard},
        body: {
          'ids': validIds,
          'status': ?status,
          'assignee': ?assignee,
          'priority': ?priority,
          'archive': ?archive,
          'reclaim_first': ?reclaimFirst,
          'model_override': ?modelOverride,
          'provider_override': ?providerOverride,
          if (clearModelOverride) 'clear_model_override': true,
          'reasoning_effort': ?reasoningEffort,
          if (clearReasoningEffort) 'clear_reasoning_effort': true,
        },
        boardScoped: validBoard,
      );
    case KanbanTaskComment(
      :final taskId,
      :final board,
      :final body,
      :final author,
    ):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      final trimmed = body.trim();
      if (trimmed.isEmpty) throw const FormatException('Empty comment');
      return (
        method: 'POST',
        segments: path(['tasks', validTask, 'comments']),
        query: {'profile': profile, 'board': ?validBoard},
        body: {'body': trimmed, 'author': author},
        boardScoped: validBoard,
      );
    case KanbanTaskReassign(
      :final taskId,
      :final board,
      profile: final targetProfile,
      :final reclaimFirst,
      :final reason,
    ):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      final validTarget = _validKanbanProfile(targetProfile);
      return (
        method: 'POST',
        segments: path(['tasks', validTask, 'reassign']),
        query: {'profile': profile, 'board': ?validBoard},
        body: {
          'profile': validTarget,
          'reclaim_first': reclaimFirst,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
        boardScoped: validBoard,
      );
    case KanbanTaskReclaim(:final taskId, :final board):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'POST',
        segments: path(['tasks', validTask, 'reclaim']),
        query: {'profile': profile, 'board': ?validBoard},
        body: const <String, Object?>{},
        boardScoped: validBoard,
      );
    case KanbanTaskEstimateRequest(:final taskId, :final board):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'POST',
        segments: path(['tasks', validTask, 'estimate']),
        query: {'profile': profile, 'board': ?validBoard},
        body: const <String, Object?>{},
        boardScoped: validBoard,
      );
    case KanbanDraftEstimate(:final title, :final body):
      final trimmed = title.trim();
      if (trimmed.isEmpty) throw const FormatException('Title required');
      return (
        method: 'POST',
        segments: path(['estimate']),
        query: {'profile': profile},
        body: {
          'title': trimmed,
          if (body != null && body.trim().isNotEmpty) 'body': body,
        },
        boardScoped: null,
      );
    case KanbanTaskDecompose(:final taskId, :final board, :final author):
      final validTask = _validKanbanTask(taskId);
      final validBoard = _validKanbanBoard(board);
      return (
        method: 'POST',
        segments: path(['tasks', validTask, 'decompose']),
        query: {'profile': profile, 'board': ?validBoard},
        body: {'author': author},
        boardScoped: validBoard,
      );
    case KanbanLinkAdd(:final board, :final parentId, :final childId):
      final validBoard = _validKanbanBoard(board);
      final validParent = _validKanbanTask(parentId);
      final validChild = _validKanbanTask(childId);
      if (validParent == validChild) {
        throw const FormatException('Self-link not allowed');
      }
      return (
        method: 'POST',
        segments: path(['links']),
        query: {'profile': profile, 'board': ?validBoard},
        body: {'parent_id': validParent, 'child_id': validChild},
        boardScoped: validBoard,
      );
    case KanbanLinkRemove(:final board, :final parentId, :final childId):
      final validBoard = _validKanbanBoard(board);
      final validParent = _validKanbanTask(parentId);
      final validChild = _validKanbanTask(childId);
      return (
        method: 'DELETE',
        segments: path(['links']),
        query: {
          'profile': profile,
          'board': ?validBoard,
          'parent_id': validParent,
          'child_id': validChild,
        },
        body: null,
        boardScoped: validBoard,
      );
  }
}
