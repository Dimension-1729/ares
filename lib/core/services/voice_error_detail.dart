// Sanitized, key-free error details for client-direct voice logging.
//
// A provider transport failure must never carry the API key, the base URL or
// a credentialed URI into a log line. Typed fields are extracted first (never
// the whole exception), then the assembled string goes through the gateway's
// redaction rules plus explicit removal of the known secrets of the call.
import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../history/transcript_redaction.dart';

/// A voice failure whose message is built from localised, key-free strings
/// (provider name at most). The sanitizer keeps such a message, still
/// redacted, instead of dropping to the bare runtime type, so callers that
/// must not import the direct-voice module can log and surface it safely.
abstract interface class SurfacedVoiceException implements Exception {
  String get surfacedMessage;
}

/// The provider name as shown to the person in a voice failure message. It
/// comes from the gateway's config, so it is reduced to a short plain label:
/// anything URL-, credential- or key-shaped becomes the generic `TTS`.
String safeVoiceProviderLabel(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      RegExp(r'://|[@?=/\\]').hasMatch(trimmed) ||
      RegExp(
        r'(?:^|[^A-Za-z0-9])sk[-_]',
        caseSensitive: false,
      ).hasMatch(trimmed)) {
    return 'TTS';
  }
  final cleaned = trimmed
      .replaceAll(RegExp(r'[^\p{L}\p{N} ._()+-]', unicode: true), '')
      .trim();
  if (cleaned.isEmpty) return 'TTS';
  return cleaned.length > 32 ? cleaned.substring(0, 32).trim() : cleaned;
}

/// Whether [error] is a failure to reach the provider at all (DNS, refused
/// connection, TLS), as opposed to a programming or encoding error.
bool isVoiceTransportError(Object error) =>
    error is http.ClientException ||
    error is SocketException ||
    error is TlsException ||
    error is HttpException;

/// One sanitized log detail for a failed provider call. Typed safe fields
/// only: TimeoutException keeps just the provider, http.ClientException its
/// message without the URI, SocketException the OS message without the
/// address, TlsException its message. Anything else is the runtime type
/// alone. An empty typed extraction falls back to the runtime type, so a
/// log line is never blank. The call's own secrets (key, full URI, base URL
/// and their hosts) are removed first, then the gateway's redaction rules,
/// bare ElevenLabs-style `sk_<hex>` keys and any http/https/wss URL; the
/// result is truncated to 160 characters.
String sanitizeVoiceErrorDetail(
  Object error, {
  String provider = '',
  String? apiKey,
  String? baseUrl,
  Uri? uri,
}) {
  final String typed;
  if (error is TimeoutException) {
    typed = provider;
  } else if (error is http.ClientException) {
    typed = error.message; // never error.uri
  } else if (error is SocketException) {
    typed = error.osError?.message ?? ''; // never the address
  } else if (error is TlsException) {
    typed = error.message;
  } else if (error is SurfacedVoiceException) {
    typed = error.surfacedMessage; // key-free by construction
  } else {
    typed = error.runtimeType.toString();
  }
  // Never a blank line: an empty extraction (TimeoutException without a
  // provider, SocketException without an osError) names the type.
  var out = typed.trim().isEmpty ? error.runtimeType.toString() : typed;
  // The call's own secrets first, before any pattern-based redaction: the
  // key, the full URI, the base URL and their hosts.
  final key = apiKey;
  if (key != null && key.isNotEmpty) {
    out = out.replaceAll(key, redactedMark);
  }
  final url = uri?.toString();
  if (url != null && url.isNotEmpty) {
    out = out.replaceAll(url, redactedMark);
  }
  final base = baseUrl;
  if (base != null && base.isNotEmpty) {
    out = out.replaceAll(base, redactedMark);
    final baseHost = Uri.tryParse(base)?.host;
    if (baseHost != null && baseHost.isNotEmpty) {
      out = out.replaceAll(baseHost, redactedMark);
    }
  }
  final uriHost = uri?.host;
  if (uriHost != null && uriHost.isNotEmpty) {
    out = out.replaceAll(uriHost, redactedMark);
  }
  out = redactSecrets(out);
  // Bare ElevenLabs-style keys, even when no apiKey was passed in.
  out = out.replaceAll(
    RegExp(r'(?<![A-Za-z0-9_-])sk_[A-Za-z0-9_-]{8,}(?![A-Za-z0-9_-])'),
    redactedMark,
  );
  out = out.replaceAll(RegExp(r'(?:https?|wss?)://\S+'), redactedMark);
  if (out.length > 160) out = out.substring(0, 160);
  return out;
}
