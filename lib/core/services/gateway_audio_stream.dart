// Streaming audio transport over the Hermes Agent 1.0 audio routes.
//
// Wire contracts (hermes-agent/hermes_cli/web_routers/audio.py):
// - GET  /api/audio/voice-config       (lines 152-181; stt.streaming from
//                                       speech/voice/client_config.py:252-259)
// - GET  /api/audio/elevenlabs/voices  (lines 223-296)
// - POST /api/audio/speak              (lines 298-353; TTSSpeakRequest in
//                                       hermes_cli/web_models.py:275-276)
// - POST /api/audio/tts-lease          (lines 355-396; TTSLeaseRequest in
//                                       hermes_cli/web_models.py:284-289)
// - POST /api/audio/stt-lease          (lines 492-525; STTLeaseRequest in
//                                       hermes_cli/web_models.py:290-296)
// - WS   /api/audio/transcribe-stream  (lines 527-608)
// - WS   /api/audio/speak-stream       (lines 610-791)
//
// Auth mirrors `/api/ws` (NextGenGateway / WsClient): single-use ticket from
// `POST /api/auth/ws-ticket` sent via subprotocol
// `['hermes-gateway-v1', 'hermes-gateway-ticket.<ticket>']`, or `?token=` for
// token-mode and managed loopback connections. All HTTP requests reuse the
// owning gateway's existing DashboardClient.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../nextgen/data/nextgen_gateway.dart';
import '../models/client_certificate.dart';
import 'client_direct_voice.dart';
import 'connection_manager.dart';
import 'connection_mutation_barrier.dart';
import 'desktop_local_runtime/desktop_local_runtime_config.dart';
import 'hermes_sign_in.dart';
import 'tailnet_runtime.dart';
import 'tls_client_factory.dart';
import 'ws_client.dart';

/// Custom WebSocket dialer seam for unit and widget tests.
typedef AudioWebSocketDialer =
    Future<WebSocket> Function(
      Uri uri, {
      Map<String, dynamic>? headers,
      Iterable<String>? protocols,
    });

/// Per-gateway capability flags learned lazily from probes and upgrade results.
///
/// An older gateway (pre-1.0) lacks the streaming audio routes (HTTP 404/405 or
/// refused upgrade). Recording that refusal here avoids repeated probes while
/// silently keeping the existing fallback behaviour.
class GatewayAudioCapabilities {
  /// Cached verdict for `WS /api/audio/transcribe-stream`.
  /// `null` = unknown, `false` = unsupported on this gateway.
  bool? sttStreamSupported;

  /// Cached verdict for `POST /api/audio/stt-lease`.
  bool? sttLeaseSupported;

  /// Cached verdict for `WS /api/audio/speak-stream`.
  /// `null` = unknown, `false` = unsupported on this gateway.
  bool? ttsStreamSupported;

  /// Cached verdict for `POST /api/audio/tts-lease`.
  bool? ttsLeaseSupported;

  /// Cached verdict for `POST /api/audio/speak` (non-streaming server TTS
  /// fallback). `null` = unknown, `false` = unsupported (404/405).
  bool? serverSpeakSupported;

  /// Cached verdict for `GET /api/audio/elevenlabs/voices`.
  bool? elevenLabsVoicesSupported;

  /// Cached `stt.streaming` flag from `GET /api/audio/voice-config`.
  bool? voiceConfigSttStreaming;
  DateTime? voiceConfigFetchedAt;

  void reset() {
    sttStreamSupported = null;
    sttLeaseSupported = null;
    ttsStreamSupported = null;
    ttsLeaseSupported = null;
    serverSpeakSupported = null;
    elevenLabsVoicesSupported = null;
    voiceConfigSttStreaming = null;
    voiceConfigFetchedAt = null;
  }
}

/// Decoded audio payload returned by `POST /api/audio/speak`.
@immutable
class ServerSpokenAudio {
  const ServerSpokenAudio({
    required this.bytes,
    required this.mimeType,
    this.provider,
  });

  final Uint8List bytes;
  final String mimeType;
  final String? provider;
}

/// Non-secret ElevenLabs voice metadata returned by
/// `GET /api/audio/elevenlabs/voices` (`audio.py:223-296`).
@immutable
class ServerElevenLabsVoice {
  const ServerElevenLabsVoice({
    required this.voiceId,
    required this.name,
    required this.label,
  });

  final String voiceId;
  final String name;
  final String label;
}

@immutable
class ServerElevenLabsVoicesResult {
  const ServerElevenLabsVoicesResult({
    required this.available,
    required this.voices,
    this.error,
  });

  final bool available;
  final List<ServerElevenLabsVoice> voices;
  final String? error;
}

/// Active `/api/audio/transcribe-stream` session.
///
/// Protocol (`hermes_cli/web_routers/audio.py:527-608`):
///   client -> `{"sample_rate": N}` (8000..48000), binary s16le mono PCM frames,
///             `{"eos": true}` to finalise (disconnect = cancel)
///   server -> `{"type": "partial", "text": "..."}`
///             `{"type": "final", "transcript": "...", "provider": "..."}`
///             `{"type": "error", "message": "..."}`
///
/// Audio bytes are never written to logs or disk.
abstract interface class GatewayTranscribeStreamSession {
  /// Sends one binary s16le mono PCM frame. No-op once ended or cancelled.
  void pushAudio(Uint8List pcmBytes);

  /// Sends `{"eos": true}` and waits up to [timeout] for the server's `final`
  /// frame. Returns the trimmed transcript, or `null` if the server returned an
  /// error, disconnected early or timed out.
  Future<String?> stop({Duration timeout = const Duration(seconds: 10)});

  /// Cancels the stream immediately by closing the socket without `eos`.
  Future<void> cancel();
}

class _LiveTranscribeStreamSession implements GatewayTranscribeStreamSession {
  _LiveTranscribeStreamSession({
    required this._socket,
    required this.onPartial,
    this.onServerError,
    this.onUnexpectedClose,
    this.onUnsupported,
  }) {
    _sub = _socket.listen(
      _onMessage,
      onError: (_) => _finishError(unexpectedClose: true),
      onDone: () => _finishError(unexpectedClose: true),
      cancelOnError: true,
    );
  }

  /// Upper bound on a single live partial update (characters).
  static const maxPartialChars = 32 * 1024;

  /// Upper bound on the final transcript returned by the gateway (characters).
  static const maxFinalChars = 64 * 1024;

  /// Upper bound on a single outbound binary PCM frame (bytes, ~2 s at 16 kHz).
  static const maxOutboundFrameBytes = 64 * 1024;

  final WebSocket _socket;
  final void Function(String text) onPartial;
  final void Function(String message)? onServerError;
  final void Function()? onUnexpectedClose;
  final void Function()? onUnsupported;

  StreamSubscription<dynamic>? _sub;
  Completer<String?>? _stopCompleter;
  Timer? _stopTimer;
  bool _closed = false;
  bool _eosSent = false;
  bool _settled = false;
  String? _lastError;

  static String _capText(String raw, int limit) =>
      raw.length <= limit ? raw : raw.substring(0, limit);

  void _onMessage(dynamic raw) {
    if (_closed || _settled) return;
    if (raw is! String) return;
    Map<String, dynamic> frame;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      frame = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }
    final type = frame['type'];
    if (type == 'partial') {
      final text = frame['text'];
      if (text is String && text.isNotEmpty) {
        onPartial(_capText(text, maxPartialChars));
      }
      return;
    }
    if (type == 'final') {
      final transcript = frame['transcript'];
      final text = transcript is String
          ? _capText(transcript.trim(), maxFinalChars)
          : '';
      _settled = true;
      _completeStop(text);
      unawaited(_closeSocket());
      return;
    }
    if (type == 'error') {
      final message = (frame['message'] ?? '').toString().trim();
      _lastError = message.isEmpty ? 'live transcription failed' : message;
      final lower = _lastError!.toLowerCase();
      if (lower.contains('no live stt')) {
        onUnsupported?.call();
      }
      _settled = true;
      _completeStop(null);
      onServerError?.call(_lastError!);
      unawaited(_closeSocket());
    }
  }

  void _finishError({required bool unexpectedClose}) {
    if (_settled) return;
    _settled = true;
    final wasStopping = _eosSent;
    _completeStop(null);
    unawaited(_closeSocket());
    if (unexpectedClose && !wasStopping) {
      onUnexpectedClose?.call();
    }
  }

  void _completeStop(String? transcript) {
    _stopTimer?.cancel();
    _stopTimer = null;
    final completer = _stopCompleter;
    _stopCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(transcript);
    }
  }

  @override
  void pushAudio(Uint8List pcmBytes) {
    if (_closed || _settled || _eosSent || pcmBytes.isEmpty) return;
    if (_socket.readyState != WebSocket.open) return;
    try {
      if (pcmBytes.length <= maxOutboundFrameBytes) {
        _socket.add(pcmBytes);
      } else {
        // Slice large buffers so each binary WS frame stays bounded.
        for (var offset = 0; offset < pcmBytes.length;) {
          final end = (offset + maxOutboundFrameBytes).clamp(
            0,
            pcmBytes.length,
          );
          _socket.add(Uint8List.sublistView(pcmBytes, offset, end));
          offset = end;
        }
      }
    } catch (_) {
      _finishError(unexpectedClose: true);
    }
  }

  @override
  Future<String?> stop({Duration timeout = const Duration(seconds: 10)}) async {
    if (_settled || _closed) {
      return null;
    }
    final existing = _stopCompleter;
    if (existing != null) return existing.future;
    _eosSent = true;
    final completer = _stopCompleter = Completer<String?>();
    _stopTimer = Timer(timeout, () {
      _finishError(unexpectedClose: false);
    });
    try {
      if (_socket.readyState == WebSocket.open) {
        _socket.add(jsonEncode(const {'eos': true}));
      } else {
        _finishError(unexpectedClose: false);
      }
    } catch (_) {
      _finishError(unexpectedClose: false);
    }
    return completer.future;
  }

  @override
  Future<void> cancel() async {
    if (_closed) return;
    _settled = true;
    _completeStop(null);
    await _closeSocket();
  }

  Future<void> _closeSocket() async {
    if (_closed) return;
    _closed = true;
    _stopTimer?.cancel();
    _stopTimer = null;
    final sub = _sub;
    _sub = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    try {
      await _socket.close();
    } catch (_) {}
  }
}

/// Active `/api/audio/speak-stream` session.
///
/// Protocol (`hermes_cli/web_routers/audio.py:610-791`):
///   client -> `{"text": "..."}` (incremental or full),
///             `{"done": true}` when all text has been sent,
///             `{"stop": true}` + disconnect for immediate barge-in
///   server -> `{"type": "start", "sample_rate": N, "channels": 1}`,
///             binary raw s16le PCM frames,
///             `{"type": "end"}` or `{"type": "fallback"}`
///
/// Audio bytes are never written to logs or disk.
abstract interface class GatewaySpeakStreamSession {
  /// Sends an incremental text delta to be chunked and synthesised server-side.
  void appendText(String delta);

  /// Signals that no more text will arrive (`{"done": true}`).
  void finish();

  /// Barge-in: sends `{"stop": true}` to cancel server-side synthesis at once
  /// and closes the WebSocket.
  Future<void> stop();
}

class _LiveSpeakStreamSession implements GatewaySpeakStreamSession {
  _LiveSpeakStreamSession({
    required this._socket,
    required this.onStart,
    required this.onPcm,
    required this.onEnd,
    required this.onFallback,
    this.onDisconnect,
  }) {
    _sub = _socket.listen(
      _onMessage,
      onError: (_) => _handleDisconnect(),
      onDone: _handleDisconnect,
      cancelOnError: true,
    );
  }

  /// Upper bound on total outbound text fed to one speech stream (characters).
  static const maxTotalTextChars = 64 * 1024;

  final WebSocket _socket;
  final void Function(int sampleRate, int channels) onStart;
  final void Function(Uint8List pcm) onPcm;
  final void Function() onEnd;
  final void Function() onFallback;
  final void Function()? onDisconnect;

  StreamSubscription<dynamic>? _sub;
  bool _closed = false;
  bool _doneSent = false;
  bool _terminalReceived = false;
  int _sentChars = 0;

  void _onMessage(dynamic raw) {
    if (_closed || _terminalReceived) return;
    if (raw is List<int>) {
      if (raw.isNotEmpty) {
        onPcm(raw is Uint8List ? raw : Uint8List.fromList(raw));
      }
      return;
    }
    if (raw is! String) return;
    Map<String, dynamic> frame;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      frame = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }
    final type = frame['type'];
    if (type == 'start') {
      final rateRaw = frame['sample_rate'];
      final rate = rateRaw is num && rateRaw > 0 ? rateRaw.toInt() : 24000;
      final channelsRaw = frame['channels'];
      final channels = channelsRaw is num && channelsRaw > 0
          ? channelsRaw.toInt()
          : 1;
      onStart(rate.clamp(8000, 96000), channels.clamp(1, 2));
      return;
    }
    if (type == 'end') {
      _terminalReceived = true;
      onEnd();
      unawaited(_closeSocket());
      return;
    }
    if (type == 'fallback') {
      _terminalReceived = true;
      onFallback();
      unawaited(_closeSocket());
      return;
    }
    if (type == 'error') {
      _terminalReceived = true;
      onFallback();
      unawaited(_closeSocket());
    }
  }

  void _handleDisconnect() {
    if (_closed || _terminalReceived) return;
    _terminalReceived = true;
    unawaited(_closeSocket());
    onDisconnect?.call();
  }

  @override
  void appendText(String delta) {
    if (_closed || _doneSent || _terminalReceived || delta.isEmpty) return;
    if (_socket.readyState != WebSocket.open) return;
    final remaining = maxTotalTextChars - _sentChars;
    if (remaining <= 0) return;
    final clipped = delta.length <= remaining
        ? delta
        : delta.substring(0, remaining);
    _sentChars += clipped.length;
    try {
      _socket.add(jsonEncode(<String, dynamic>{'text': clipped}));
    } catch (_) {
      _handleDisconnect();
    }
  }

  @override
  void finish() {
    if (_closed || _doneSent || _terminalReceived) return;
    _doneSent = true;
    if (_socket.readyState != WebSocket.open) return;
    try {
      _socket.add(jsonEncode(const {'done': true}));
    } catch (_) {
      _handleDisconnect();
    }
  }

  @override
  Future<void> stop() async {
    if (_closed) return;
    _terminalReceived = true;
    try {
      if (_socket.readyState == WebSocket.open) {
        // Explicit server-side barge-in frame (`audio.py:759-760`).
        _socket.add(jsonEncode(const {'stop': true}));
      }
    } catch (_) {}
    await _closeSocket();
  }

  Future<void> _closeSocket() async {
    if (_closed) return;
    _closed = true;
    final sub = _sub;
    _sub = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    try {
      await _socket.close();
    } catch (_) {}
  }
}

/// Shared audio streaming transport for one gateway connection and profile.
///
/// Reuses the owning gateway's [DashboardClient], profile, headers and client
/// certificate — never creates a separate login or second REST client.
class GatewayAudioTransport {
  GatewayAudioTransport({
    required this.connectionId,
    required this.dashboard,
    required this.useSubprotocolTicket,
    String? profile,
    this.clientCertificate,
    this.customHeaders = const {},
    this.voiceConfigTtl = const Duration(seconds: 60),
    this.connectTimeout = const Duration(seconds: 5),
    this._tlsClientFactory = const TlsClientFactory(),
    this._dialer,
    Stream<void>? reconnected,
  }) : profile = (profile == null || profile.trim().isEmpty)
           ? null
           : profile.trim() {
    _accountEpoch = ConnectionMutationBarrier.capture(connectionId);
    ConnectionMutationBarrier.addListener(_onAccountMutation);
    _reconnectedSub = reconnected?.listen((_) => resetCapabilities());
  }

  factory GatewayAudioTransport.fromNextGen(
    NextGenGateway gateway, {
    bool? desktopLocalTokenWs,
    AudioWebSocketDialer? dialer,
  }) {
    final localTokenWs = desktopLocalTokenWs ?? isDesktopLocalRuntimeEnabled;
    final deploymentToken = gateway.dashboard.deploymentToken;
    final useSubprotocolTicket =
        deploymentToken == null ||
        (gateway.connection.isLocalDevice && !localTokenWs);
    // Audio sockets share the chat socket's transport: an embedded-Tailscale
    // connection dials through its node (#409). A stopped node fails closed
    // (every dial reports unavailable) instead of using the system network.
    TlsClientFactory tls = const TlsClientFactory();
    var effectiveDialer = dialer;
    try {
      tls = TailnetRuntime.factoryForConnection(gateway.connection);
    } on StateError {
      effectiveDialer = _tailnetUnavailableDialer;
    }
    return GatewayAudioTransport(
      connectionId: gateway.connection.id,
      dashboard: gateway.dashboard,
      profile: gateway.profile,
      useSubprotocolTicket: useSubprotocolTicket,
      clientCertificate: gateway.connection.clientCertificate,
      customHeaders: gateway.connection.customHeaders,
      reconnected: gateway.reconnected,
      tlsClientFactory: tls,
      dialer: effectiveDialer,
    );
  }

  static Future<WebSocket> _tailnetUnavailableDialer(
    Uri uri, {
    Map<String, dynamic>? headers,
    Iterable<String>? protocols,
  }) => Future<WebSocket>.error(
    StateError('Embedded Tailscale native support is unavailable'),
  );

  @visibleForTesting
  TlsClientFactory get debugTlsClientFactory => _tlsClientFactory;

  final String connectionId;
  final DashboardClient dashboard;
  final String? profile;
  final bool useSubprotocolTicket;
  final ClientCertificateConfig? clientCertificate;
  final Map<String, String> customHeaders;
  final Duration voiceConfigTtl;
  final Duration connectTimeout;
  final TlsClientFactory _tlsClientFactory;
  final AudioWebSocketDialer? _dialer;

  final GatewayAudioCapabilities capabilities = GatewayAudioCapabilities();
  Object? _accountEpoch;
  StreamSubscription<void>? _reconnectedSub;
  bool _disposed = false;

  /// Active streaming sessions tracked so [dispose] closes any socket still
  /// open without leaking file descriptors.
  final Set<GatewayTranscribeStreamSession> _activeTranscribeSessions = {};
  final Set<GatewaySpeakStreamSession> _activeSpeakSessions = {};

  bool get _isCurrent =>
      !_disposed &&
      ConnectionMutationBarrier.isCurrent(connectionId, _accountEpoch);

  void _onAccountMutation() {
    if (_disposed) return;
    if (!ConnectionMutationBarrier.isCurrent(connectionId, _accountEpoch)) {
      _accountEpoch = ConnectionMutationBarrier.capture(connectionId);
      resetCapabilities();
    }
  }

  /// Drops cached capability verdicts (for example after gateway reconnect).
  void resetCapabilities() {
    capabilities.reset();
  }

  Map<String, String>? get _profileQuery =>
      profile == null ? null : <String, String>{'profile': profile!};

  /// Returns `true` when this gateway reports `stt.streaming: true` in
  /// `GET /api/audio/voice-config` and has not refused `/api/audio/transcribe-stream`.
  ///
  /// Older gateways (404/405) silently return `false` and cache that verdict.
  Future<bool> isStreamingSttAvailable() async {
    if (!_isCurrent) return false;
    if (capabilities.sttStreamSupported == false) return false;
    final cached = capabilities.voiceConfigSttStreaming;
    final fetchedAt = capabilities.voiceConfigFetchedAt;
    if (cached != null &&
        fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < voiceConfigTtl) {
      return cached;
    }
    try {
      final response = await dashboard.apiRequest(
        'GET',
        'audio/voice-config',
        queryParameters: _profileQuery,
        timeout: const Duration(seconds: 5),
      );
      if (!_isCurrent) return false;
      if (response.statusCode == 404 || response.statusCode == 405) {
        capabilities.sttStreamSupported = false;
        capabilities.voiceConfigSttStreaming = false;
        capabilities.voiceConfigFetchedAt = DateTime.now();
        return false;
      }
      if (response.statusCode != 200) return false;
      final parsed = parseVoiceClientConfig(jsonDecode(response.body));
      final streaming = parsed?.sttStreaming == true;
      capabilities.voiceConfigSttStreaming = streaming;
      capabilities.voiceConfigFetchedAt = DateTime.now();
      return streaming;
    } catch (_) {
      return false;
    }
  }

  /// Best-effort STT engine warm-up / release (`POST /api/audio/stt-lease`).
  ///
  /// Contract: `hermes_cli/web_routers/audio.py:492-525`,
  /// `hermes_cli/web_models.py:290-296`.
  /// Never throws; HTTP 404/405 marks the lease route unsupported on this
  /// gateway so older hosts are not probed again.
  Future<void> setSttLease({
    required String lease,
    required bool active,
  }) async {
    if (!_isCurrent || capabilities.sttLeaseSupported == false) return;
    final trimmed = lease.trim();
    if (trimmed.isEmpty) return;
    try {
      final response = await dashboard.apiRequest(
        'POST',
        'audio/stt-lease',
        body: <String, dynamic>{'lease': trimmed, 'active': active},
        queryParameters: _profileQuery,
        timeout: const Duration(seconds: 15),
      );
      if (response.statusCode == 404 || response.statusCode == 405) {
        capabilities.sttLeaseSupported = false;
      }
    } catch (_) {
      // Warm-up is an optimisation; recording must proceed without it.
    }
  }

  /// Opens `WS /api/audio/transcribe-stream` and sends the initial
  /// `{"sample_rate": sampleRate}` handshake frame.
  ///
  /// Returns `null` when the gateway is older, refuses the upgrade, rejects
  /// auth or times out — never throws or surfaces an error banner.
  Future<GatewayTranscribeStreamSession?> openTranscribeStream({
    required int sampleRate,
    required void Function(String text) onPartial,
    void Function(String message)? onServerError,
    void Function()? onUnexpectedClose,
  }) async {
    if (!_isCurrent || capabilities.sttStreamSupported == false) return null;
    if (sampleRate < 8000 || sampleRate > 48000) return null;

    final socket = await _dialAudioSocket(
      routeSegment: 'transcribe-stream',
      onRouteUnsupported: () {
        capabilities.sttStreamSupported = false;
      },
    );
    if (socket == null) return null;
    if (!_isCurrent) {
      unawaited(socket.close().catchError((Object _) {}));
      return null;
    }

    try {
      socket.add(jsonEncode(<String, dynamic>{'sample_rate': sampleRate}));
    } catch (_) {
      unawaited(socket.close().catchError((Object _) {}));
      return null;
    }

    late final _LiveTranscribeStreamSession session;
    session = _LiveTranscribeStreamSession(
      socket: socket,
      onPartial: onPartial,
      onServerError: onServerError,
      onUnexpectedClose: onUnexpectedClose,
      onUnsupported: () {
        capabilities.sttStreamSupported = false;
      },
    );
    _activeTranscribeSessions.add(session);
    unawaited(
      socket.done.whenComplete(() {
        _activeTranscribeSessions.remove(session);
      }),
    );
    return session;
  }

  /// Upper bound on decoded audio bytes accepted from `POST /api/audio/speak`.
  static const maxServerSpeakAudioBytes = 16 * 1024 * 1024;

  /// Upper bound on text length sent to `POST /api/audio/speak`.
  static const maxServerSpeakTextChars = 64 * 1024;

  /// Synthesises [text] via the non-streaming server route
  /// `POST /api/audio/speak` (`hermes_cli/web_routers/audio.py:298-353`,
  /// `TTSSpeakRequest` in `hermes_cli/web_models.py:275-276`).
  ///
  /// Returns `null` silently on older gateways (HTTP 404/405, cached on
  /// [capabilities]), provider errors, timeouts or malformed payloads so the
  /// caller can fall back to device TTS with no error noise. Audio bytes are
  /// decoded strictly in memory and never logged or written to disk.
  Future<ServerSpokenAudio?> speakText(String text, {Duration? timeout}) async {
    if (!_isCurrent || capabilities.serverSpeakSupported == false) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final clipped = trimmed.length <= maxServerSpeakTextChars
        ? trimmed
        : trimmed.substring(0, maxServerSpeakTextChars);
    final effectiveTimeout =
        timeout ??
        Duration(seconds: (45 + (clipped.length ~/ 250)).clamp(45, 120));
    try {
      final response = await dashboard.apiRequest(
        'POST',
        'audio/speak',
        body: <String, dynamic>{'text': clipped},
        queryParameters: _profileQuery,
        timeout: effectiveTimeout,
      );
      if (!_isCurrent) return null;
      if (response.statusCode == 404 || response.statusCode == 405) {
        capabilities.serverSpeakSupported = false;
        return null;
      }
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['ok'] != true) return null;
      final dataUrl = decoded['data_url'];
      if (dataUrl is! String || dataUrl.isEmpty) return null;
      final parsed = parseAudioDataUrl(
        dataUrl,
        fallbackMimeType: decoded['mime_type']?.toString(),
        maxBytes: maxServerSpeakAudioBytes,
      );
      if (parsed == null) return null;
      capabilities.serverSpeakSupported = true;
      final provider = decoded['provider']?.toString().trim();
      return ServerSpokenAudio(
        bytes: parsed.bytes,
        mimeType: parsed.mimeType,
        provider: (provider == null || provider.isEmpty) ? null : provider,
      );
    } catch (_) {
      return null;
    }
  }

  /// Parses a base64 `data:<mime>;base64,<payload>` audio URL in memory with a
  /// strict decoded-byte bound.
  @visibleForTesting
  static ({Uint8List bytes, String mimeType})? parseAudioDataUrl(
    String dataUrl, {
    String? fallbackMimeType,
    int maxBytes = maxServerSpeakAudioBytes,
  }) {
    final trimmed = dataUrl.trim();
    if (!trimmed.startsWith('data:')) return null;
    final comma = trimmed.indexOf(',');
    if (comma < 0) return null;
    final header = trimmed.substring(5, comma);
    if (!header.toLowerCase().contains(';base64')) return null;
    final headerMime = header.split(';').first.trim().toLowerCase();
    final fallback = (fallbackMimeType ?? '')
        .split(';')
        .first
        .trim()
        .toLowerCase();
    final mime = headerMime.startsWith('audio/')
        ? headerMime
        : fallback.startsWith('audio/')
        ? fallback
        : 'audio/mpeg';
    final encoded = trimmed.substring(comma + 1).trim();
    if (encoded.isEmpty) return null;
    // Fast upper-bound estimate before allocating decoded bytes.
    final estimatedBytes = (encoded.length * 3) ~/ 4;
    if (estimatedBytes > maxBytes + 4) return null;
    try {
      final bytes = base64Decode(encoded);
      if (bytes.isEmpty || bytes.length > maxBytes) return null;
      return (bytes: bytes, mimeType: mime);
    } catch (_) {
      return null;
    }
  }

  /// Lists server-side ElevenLabs voices via `GET /api/audio/elevenlabs/voices`
  /// (`hermes_cli/web_routers/audio.py:223-296`). Returns `null` silently on
  /// older gateways (404/405, cached on [capabilities]) or network failures.
  Future<ServerElevenLabsVoicesResult?> fetchElevenLabsVoices({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    if (!_isCurrent || capabilities.elevenLabsVoicesSupported == false) {
      return null;
    }
    try {
      final response = await dashboard.apiRequest(
        'GET',
        'audio/elevenlabs/voices',
        queryParameters: _profileQuery,
        timeout: timeout,
      );
      if (!_isCurrent) return null;
      if (response.statusCode == 404 || response.statusCode == 405) {
        capabilities.elevenLabsVoicesSupported = false;
        return null;
      }
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;
      capabilities.elevenLabsVoicesSupported = true;
      final available = decoded['available'] == true;
      final rawVoices = decoded['voices'];
      final voices = <ServerElevenLabsVoice>[];
      if (rawVoices is List) {
        for (final entry in rawVoices) {
          if (entry is! Map) continue;
          final voiceId = (entry['voice_id'] ?? '').toString().trim();
          if (voiceId.isEmpty) continue;
          final name = (entry['name'] ?? voiceId).toString().trim();
          final label = (entry['label'] ?? name).toString().trim();
          voices.add(
            ServerElevenLabsVoice(
              voiceId: voiceId,
              name: name.isEmpty ? voiceId : name,
              label: label.isEmpty ? voiceId : label,
            ),
          );
        }
      }
      final err = decoded['error']?.toString().trim();
      return ServerElevenLabsVoicesResult(
        available: available,
        voices: List.unmodifiable(voices),
        error: (err == null || err.isEmpty) ? null : err,
      );
    } catch (_) {
      return null;
    }
  }

  /// Best-effort TTS engine warm-up / release (`POST /api/audio/tts-lease`).
  ///
  /// Contract: `hermes_cli/web_routers/audio.py:355-396`,
  /// `hermes_cli/web_models.py:284-289`.
  /// Never throws; HTTP 404/405 marks the route unsupported on this gateway.
  Future<void> setTtsLease({
    required String lease,
    required bool active,
  }) async {
    if (!_isCurrent || capabilities.ttsLeaseSupported == false) return;
    final trimmed = lease.trim();
    if (trimmed.isEmpty) return;
    try {
      final response = await dashboard.apiRequest(
        'POST',
        'audio/tts-lease',
        body: <String, dynamic>{'lease': trimmed, 'active': active},
        queryParameters: _profileQuery,
        timeout: const Duration(seconds: 15),
      );
      if (response.statusCode == 404 || response.statusCode == 405) {
        capabilities.ttsLeaseSupported = false;
      }
    } catch (_) {
      // Warm-up is best-effort; toggling read-aloud must never fail.
    }
  }

  /// Opens `WS /api/audio/speak-stream` for incremental or one-shot reply TTS.
  ///
  /// Returns `null` when the gateway is older (404/405/refused upgrade) or
  /// unreachable, caching `capabilities.ttsStreamSupported = false` on route
  /// refusal so callers silently fall back with no error noise.
  Future<GatewaySpeakStreamSession?> openSpeakStream({
    required void Function(int sampleRate, int channels) onStart,
    required void Function(Uint8List pcm) onPcm,
    required void Function() onEnd,
    required void Function() onFallback,
    void Function()? onDisconnect,
  }) async {
    if (!_isCurrent || capabilities.ttsStreamSupported == false) return null;

    final socket = await _dialAudioSocket(
      routeSegment: 'speak-stream',
      onRouteUnsupported: () {
        capabilities.ttsStreamSupported = false;
      },
    );
    if (socket == null) return null;
    if (!_isCurrent) {
      unawaited(socket.close().catchError((Object _) {}));
      return null;
    }

    late final _LiveSpeakStreamSession session;
    session = _LiveSpeakStreamSession(
      socket: socket,
      onStart: onStart,
      onPcm: onPcm,
      onEnd: onEnd,
      onFallback: onFallback,
      onDisconnect: onDisconnect,
    );
    _activeSpeakSessions.add(session);
    unawaited(
      socket.done.whenComplete(() {
        _activeSpeakSessions.remove(session);
      }),
    );
    return session;
  }

  /// Builds the sibling audio WebSocket URI for `/api/audio/<routeSegment>`,
  /// matching `/api/ws` scheme, base prefix, `profile` and optional `token`.
  @visibleForTesting
  Uri buildAudioWebSocketUri(String routeSegment, {String? token}) {
    final base = Uri.parse(dashboard.baseUrl);
    final query = <String, String>{};
    if (profile != null && profile!.isNotEmpty) {
      query['profile'] = profile!;
    }
    final trimmedToken = token?.trim() ?? '';
    if (trimmedToken.isNotEmpty) {
      query['token'] = trimmedToken;
    }
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        'api',
        'audio',
        routeSegment,
      ],
      queryParameters: query.isEmpty ? null : query,
    );
  }

  Future<String?> _mintAudioSocketTicket(String routeSegment) async {
    try {
      final res = await dashboard.apiRequest(
        'POST',
        'auth/ws-ticket',
        timeout: connectTimeout,
      );
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final ticket = decoded is Map ? decoded['ticket'] : null;
        if (ticket is String && ticket.isNotEmpty) return ticket;
      }
      // Webapp loopback listeners mint per-socket tickets via
      // `POST /api/webapp/socket-ticket?socket=<routeSegment>`.
      if (res.statusCode == 404) {
        final fallbackRes = await dashboard.apiRequest(
          'POST',
          'webapp/socket-ticket',
          queryParameters: {'socket': routeSegment},
          timeout: connectTimeout,
        );
        if (fallbackRes.statusCode == 200) {
          final decoded = jsonDecode(fallbackRes.body);
          final ticket = decoded is Map ? decoded['ticket'] : null;
          if (ticket is String && ticket.isNotEmpty) return ticket;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Dials `/api/audio/<routeSegment>` using the exact same auth ladder as
  /// `/api/ws` (NextGenGateway / WsClient).
  Future<WebSocket?> _dialAudioSocket({
    required String routeSegment,
    required VoidCallback onRouteUnsupported,
  }) async {
    String? ticket;
    String? token;
    if (useSubprotocolTicket) {
      ticket = await _mintAudioSocketTicket(routeSegment);
      if (ticket == null || !_isCurrent) return null;
    } else {
      token = dashboard.deploymentToken;
    }

    final uri = buildAudioWebSocketUri(routeSegment, token: token);
    final headers = <String, dynamic>{
      ...customHeaders,
      ...HermesSignInVault.instance.accessHeadersFor(uri),
    };
    final protocols = ticket != null
        ? <String>[
            WsClient.gatewayProtocol,
            '${WsClient.ticketProtocolPrefix}$ticket',
          ]
        : null;

    final customDialer = _dialer;
    if (customDialer != null) {
      try {
        return await customDialer(
          uri,
          headers: headers.isEmpty ? null : headers,
          protocols: protocols,
        ).timeout(connectTimeout);
      } on WebSocketException catch (error) {
        if (_looksLikeUnsupportedRoute(error)) onRouteUnsupported();
        return null;
      } catch (_) {
        return null;
      }
    }

    final httpClient = _NoRedirectUpgradeClient(
      _tlsClientFactory.createHttpClient(clientCertificate),
    );
    var opened = false;
    try {
      final socket = await WebSocket.connect(
        uri.toString(),
        headers: headers.isEmpty ? null : headers,
        protocols: protocols,
        customClient: httpClient,
      ).timeout(connectTimeout);
      opened = true;
      unawaited(socket.done.whenComplete(() => httpClient.close(force: true)));
      return socket;
    } on WebSocketException catch (error) {
      if (_looksLikeUnsupportedRoute(error)) onRouteUnsupported();
      return null;
    } catch (_) {
      return null;
    } finally {
      if (!opened) httpClient.close(force: true);
    }
  }

  static bool _looksLikeUnsupportedRoute(WebSocketException error) {
    final msg = error.message.toLowerCase();
    return msg.contains('404') ||
        msg.contains('405') ||
        msg.contains('was not upgraded to websocket');
  }

  /// Releases subscriptions, resets capability state and cancels any open
  /// streaming sessions. Does NOT close [dashboard] (owned by the gateway).
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    ConnectionMutationBarrier.removeListener(_onAccountMutation);
    unawaited(_reconnectedSub?.cancel());
    _reconnectedSub = null;
    final sessions = _activeTranscribeSessions.toList();
    _activeTranscribeSessions.clear();
    for (final session in sessions) {
      unawaited(session.cancel());
    }
    final speakSessions = _activeSpeakSessions.toList();
    _activeSpeakSessions.clear();
    for (final session in speakSessions) {
      unawaited(session.stop());
    }
    capabilities.reset();
  }
}

/// Prevents HTTP redirects during WebSocket upgrades so auth credentials are
/// never forwarded to another origin.
final class _NoRedirectUpgradeClient implements HttpClient {
  _NoRedirectUpgradeClient(this.inner);

  final HttpClient inner;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri uri) async {
    final request = await inner.openUrl(method, uri);
    return request..followRedirects = false;
  }

  @override
  void close({bool force = false}) => inner.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Audio socket upgrade only supports openUrl');
}
