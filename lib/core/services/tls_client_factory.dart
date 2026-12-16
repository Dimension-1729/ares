import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models/client_certificate.dart';
import 'android_user_ca_store.dart';
import 'tailnet_transport.dart';

typedef HttpClientBuilder = HttpClient Function(SecurityContext context);

HttpClient _defaultHttpClientBuilder(SecurityContext context) =>
    HttpClient(context: context);

/// Builds the `dart:io` TLS layer used by every Hermes HTTP and WebSocket
/// transport.
///
/// Server trust starts from the platform roots (`withTrustedRoots: true`) and
/// optionally adds Android user-installed CA certificates loaded from
/// `AndroidCAStore` (`user:*` aliases) via `setTrustedCertificatesBytes`.
/// There is no `badCertificateCallback` here, so untrusted certificates and
/// hostname mismatches are always rejected. A configured client certificate
/// must load successfully; failures throw rather than retrying without it.
class TlsClientFactory {
  const TlsClientFactory({
    this.httpClientBuilder = _defaultHttpClientBuilder,
    this.trustedCertificatePaths = const <String>[],
    this.trustedCertificateBytes = const <Uint8List>[],
    this.includeAndroidUserCas = true,
    this.tailnetDialer,
    this.tailnetDialerProvider,
  }) : assert(tailnetDialer == null || tailnetDialerProvider == null);

  final HttpClientBuilder httpClientBuilder;

  /// Null for normal direct networking. When present, both REST and WebSocket
  /// clients created by this factory use the same origin-restricted dialer.
  final TailnetDialer? tailnetDialer;

  /// Resolves the active origin-restricted dialer for each new connection.
  final TailnetDialer Function()? tailnetDialerProvider;

  /// Extra PEM trust anchors (private CA certificates) to trust in addition to
  /// the platform roots. Empty by default: production server trust stays at
  /// the platform default plus any Android user-installed CAs.
  final List<String> trustedCertificatePaths;

  /// Extra PEM-encoded X.509 trust anchors applied via
  /// `SecurityContext.setTrustedCertificatesBytes` in addition to the platform
  /// roots (and, when [includeAndroidUserCas] is true, loaded Android user
  /// CAs).
  final List<Uint8List> trustedCertificateBytes;

  /// Whether to include validated Android `user:*` CA certificates loaded by
  /// [AndroidUserCaStore]. Empty on non-Android platforms and when no user CAs
  /// are installed.
  final bool includeAndroidUserCas;

  List<Uint8List> get _androidUserCas => includeAndroidUserCas
      ? AndroidUserCaStore.trustedCertificates
      : const <Uint8List>[];

  /// True when this factory adds extra server trust anchors beyond the process
  /// default [SecurityContext].
  bool get hasCustomTrustAnchors =>
      trustedCertificatePaths.isNotEmpty ||
      trustedCertificateBytes.isNotEmpty ||
      _androidUserCas.isNotEmpty;

  SecurityContext? securityContextFor(ClientCertificateConfig? config) {
    final androidUserCas = _androidUserCas;
    final hasExtraTrust =
        trustedCertificatePaths.isNotEmpty ||
        trustedCertificateBytes.isNotEmpty ||
        androidUserCas.isNotEmpty;
    if (config == null && !hasExtraTrust) return null;

    final context = SecurityContext(withTrustedRoots: true);
    final applied = trustedCertificateBytes.isEmpty ? null : <String>{};
    var addedTrustedBytes = false;
    for (final certBytes in androidUserCas) {
      if (_applyTrustedCertificateBytes(
        context,
        certBytes,
        prevalidated: true,
        applied: applied,
      )) {
        addedTrustedBytes = true;
      }
    }
    for (final certBytes in trustedCertificateBytes) {
      if (_applyTrustedCertificateBytes(
        context,
        certBytes,
        prevalidated: false,
        applied: applied,
      )) {
        addedTrustedBytes = true;
      }
    }

    if (config == null) {
      if (trustedCertificatePaths.isEmpty && !addedTrustedBytes) {
        return null;
      }
      for (final path in trustedCertificatePaths) {
        context.setTrustedCertificates(path);
      }
      return context;
    }

    try {
      for (final path in trustedCertificatePaths) {
        context.setTrustedCertificates(path);
      }
      return context
        ..useCertificateChain(config.certificatePemPath)
        ..usePrivateKey(
          config.privateKeyPemPath,
          password: config.privateKeyPassword,
        );
    } catch (_) {
      // Do not include paths or key material in the user-visible error.
      throw const TlsClientConfigurationException(
        'The saved client certificate could not be loaded.',
      );
    }
  }

  static bool _applyTrustedCertificateBytes(
    SecurityContext context,
    Uint8List rawBytes, {
    required bool prevalidated,
    required Set<String>? applied,
  }) {
    final pemBytes = prevalidated
        ? rawBytes
        : AndroidUserCaStore.validateCertificateBytes(rawBytes);
    if (pemBytes == null) return false;
    if (applied != null && !applied.add(String.fromCharCodes(pemBytes))) {
      return true;
    }
    try {
      context.setTrustedCertificatesBytes(pemBytes);
      return true;
    } catch (_) {
      return false;
    }
  }

  HttpClient createHttpClient(ClientCertificateConfig? config) {
    final context = securityContextFor(config);
    // The app deliberately avoids pooled keep-alive sockets: dart:io can hold
    // a socket the server already closed and only notice on the next request,
    // which then hangs instead of reconnecting. Preserve that per-request
    // connection behaviour for both plain and mutually-authenticated TLS.
    final effectiveContext = context ?? SecurityContext.defaultContext;
    final client = httpClientBuilder(effectiveContext);
    if (tailnetDialer != null || tailnetDialerProvider != null) {
      client.findProxy = (_) => 'DIRECT';
      client.connectionFactory = (uri, proxyHost, proxyPort) {
        final dialer = tailnetDialerProvider?.call() ?? tailnetDialer!;
        return dialer.connectionFactoryWithContext(
          effectiveContext,
          uri,
          proxyHost,
          proxyPort,
        );
      };
    }
    return client..idleTimeout = Duration.zero;
  }

  http.Client createRestClient(ClientCertificateConfig? config) {
    return IOClient(createHttpClient(config));
  }
}

class TlsClientConfigurationException implements Exception {
  final String message;

  const TlsClientConfigurationException(this.message);

  @override
  String toString() => message;
}
