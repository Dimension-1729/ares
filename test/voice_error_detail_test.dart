// Unit coverage for sanitizeVoiceErrorDetail: every secret shape a
// provider transport failure can smuggle into a log line is removed, while
// the useful typed detail survives, redacted and truncated.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/client_direct_voice.dart'
    show ClientDirectVoiceException;
import 'package:hermes_android/core/services/voice_error_detail.dart';
import 'package:http/http.dart' as http;

void main() {
  // Assembled from adjacent literals so this source never holds one
  // complete key-shaped token.
  const bareKey = 'sk_' 'Zx9yKa1b2c3d4E5f';

  test('ClientException keeps the message, drops the URI and its host', () {
    final detail = sanitizeVoiceErrorDetail(
      http.ClientException(
        'GET https://tts.invalid/v1/audio/speech refused',
        Uri.parse('https://tts.invalid/v1/audio/speech'),
      ),
      baseUrl: 'https://tts.invalid/v1',
      uri: Uri.parse('https://tts.invalid/v1/audio/speech'),
    );
    expect(detail, contains('refused'));
    expect(detail, isNot(contains('tts.invalid')));
    expect(detail, isNot(contains('audio/speech')));
    expect(detail, isNot(contains('https')));
  });

  test('a bare sk_ key is redacted even with no apiKey passed', () {
    final detail = sanitizeVoiceErrorDetail(
      http.ClientException('unauthorized: $bareKey'),
    );
    expect(detail, isNot(contains(bareKey)));
    expect(detail, isNot(contains('sk_')));
  });

  test('TlsException message passes through, still redacted', () {
    final detail = sanitizeVoiceErrorDetail(
      const TlsException('handshake failed at https://tts.invalid/v1'),
    );
    expect(detail, contains('handshake'));
    expect(detail, isNot(contains('tts.invalid')));
  });

  test('over-long details are truncated to 160 characters', () {
    final detail = sanitizeVoiceErrorDetail(TlsException('x' * 300));
    expect(detail, hasLength(160));
  });

  test('an empty typed extraction falls back to the runtime type', () {
    expect(
      sanitizeVoiceErrorDetail(TimeoutException('')),
      'TimeoutException',
    );
    expect(
      sanitizeVoiceErrorDetail(const SocketException('failed')),
      'SocketException',
    );
    expect(
      sanitizeVoiceErrorDetail(const ClientDirectVoiceException('   ')),
      'ClientDirectVoiceException',
    );
  });
}
