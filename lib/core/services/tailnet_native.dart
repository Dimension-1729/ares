import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'tailnet_settings.dart';

const bool tailnetNativeBuildEnabled = bool.fromEnvironment(
  'ARES_EMBEDDED_TAILSCALE',
  defaultValue: true,
);

final class TailnetNodeStatus {
  const TailnetNodeStatus({
    required this.state,
    this.tailscaleIps = const <String>[],
    this.lastError,
  });

  final String state;
  final List<String> tailscaleIps;
  final String? lastError;

  bool get isRunning => state == 'running' || state == 'Running';

  Map<String, Object?> toJson() => <String, Object?>{
    'state': state,
    'tailscale_ips': tailscaleIps,
    if (lastError != null) 'last_error': lastError,
  };
}

final class TailnetNativeStartResult {
  const TailnetNativeStartResult({
    required this.status,
    required this.proxyHost,
    required this.proxyPort,
    required this.proxyUsername,
    required this.proxyPassword,
  });

  final TailnetNodeStatus status;
  final String proxyHost;
  final int proxyPort;
  final String proxyUsername;
  final String proxyPassword;

  @override
  String toString() => 'TailnetNativeStartResult(${status.toJson()})';
}

abstract interface class TailnetNodeBackend {
  Future<bool> isAvailable();

  Future<TailnetNativeStartResult> start({
    required String stateDirectory,
    required String authKey,
    required TailnetConnectionSettings settings,
  });

  Future<TailnetNodeStatus> status();
  Future<void> close();
  Future<void> logout();
}

typedef TailnetBlockingRunner =
    Future<T> Function<T>(FutureOr<T> Function() callback);

Future<T> _runOnHelperIsolate<T>(FutureOr<T> Function() callback) =>
    Isolate.run(callback);

final class FfiTailnetNodeBackend implements TailnetNodeBackend {
  FfiTailnetNodeBackend({TailnetBlockingRunner? runner})
    : _runner = runner ?? _runOnHelperIsolate;

  final TailnetBlockingRunner _runner;

  @override
  Future<bool> isAvailable() => _runner(_isAvailableSync);

  @override
  Future<TailnetNativeStartResult> start({
    required String stateDirectory,
    required String authKey,
    required TailnetConnectionSettings settings,
  }) => _runner(
    () => _startSync(stateDirectory, authKey, settings),
  );

  @override
  Future<TailnetNodeStatus> status() => _runner(_statusSync);

  @override
  Future<void> close() => _runner(_closeSync);

  @override
  Future<void> logout() => _runner(_logoutSync);
}

typedef _StartNative =
    Pointer<Utf8> Function(
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Int32,
    );
typedef _StartDart =
    Pointer<Utf8> Function(
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      Pointer<Utf8>,
      int,
    );
typedef _NoArgsNative = Pointer<Utf8> Function();
typedef _NoArgsDart = Pointer<Utf8> Function();
typedef _FreeNative = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);

DynamicLibrary _openLibrary() {
  if (!tailnetNativeBuildEnabled) {
    throw const TailnetNativeException('native_library_unavailable');
  }
  try {
    return DynamicLibrary.open('libares_tailscale.so');
  } catch (_) {
    throw const TailnetNativeException('native_library_unavailable');
  }
}

bool _isAvailableSync() {
  if (!tailnetNativeBuildEnabled) return false;
  try {
    final library = _openLibrary();
    for (final symbol in const <String>[
      'ares_ts_start',
      'ares_ts_status_json',
      'ares_ts_close',
      'ares_ts_logout',
      'ares_ts_free',
    ]) {
      library.lookup(symbol);
    }
    return true;
  } catch (_) {
    return false;
  }
}

class TailnetNativeException implements Exception {
  final String code;
  const TailnetNativeException(this.code);

  @override
  String toString() => 'Embedded Tailscale native error ($code).';
}

Map<String, dynamic> _decodeAndFree(Pointer<Utf8> pointer, _FreeDart free) {
  if (pointer == nullptr) {
    throw const TailnetNativeException('native_result_unavailable');
  }
  try {
    final decoded = jsonDecode(pointer.toDartString());
    if (decoded is! Map<String, dynamic>) {
      throw const TailnetNativeException('invalid_native_result');
    }
    return decoded;
  } on TailnetNativeException {
    rethrow;
  } catch (_) {
    throw const TailnetNativeException('invalid_native_result');
  } finally {
    free(pointer);
  }
}

Never _throwNativeError(Map<String, dynamic> json) {
  const allowed = <String>{
    'already_started',
    'invalid_configuration',
    'start_failed',
    'registration_failed',
    'credential_generation_failed',
    'loopback_failed',
    'logout_failed',
    'status_unavailable',
  };
  final code = json['error'];
  throw TailnetNativeException(
    code is String && allowed.contains(code) ? code : 'native_operation_failed',
  );
}

TailnetNodeStatus _statusFromJson(Map<String, dynamic> json) {
  if (json['ok'] != true) _throwNativeError(json);
  final state = json['state'];
  final rawIps = json['tailscale_ips'] ?? const <Object>[];
  if (state is! String || state.length > 64 || rawIps is! List) {
    throw const TailnetNativeException('invalid_native_result');
  }
  final ips = <String>[];
  for (final ip in rawIps) {
    if (ip is! String || ip.length > 64) {
      throw const TailnetNativeException('invalid_native_result');
    }
    ips.add(ip);
  }
  return TailnetNodeStatus(state: state, tailscaleIps: ips);
}

TailnetNativeStartResult _startSync(
  String stateDirectory,
  String authKey,
  TailnetConnectionSettings settings,
) {
  final library = _openLibrary();
  final start = library.lookupFunction<_StartNative, _StartDart>(
    'ares_ts_start',
  );
  final free = library.lookupFunction<_FreeNative, _FreeDart>('ares_ts_free');
  final pointers = <Pointer<Utf8>>[];
  Pointer<Utf8> copy(String value) {
    final pointer = value.toNativeUtf8(allocator: malloc);
    pointers.add(pointer);
    return pointer;
  }

  try {
    final result = _decodeAndFree(
      start(
        copy(stateDirectory),
        copy(authKey),
        copy(settings.controlUrl),
        copy(settings.hostname),
        settings.ephemeral ? 1 : 0,
      ),
      free,
    );
    if (result['ok'] != true) _throwNativeError(result);
    final host = result['proxy_host'];
    final port = result['proxy_port'];
    final username = result['proxy_username'];
    final password = result['proxy_password'];
    if (host is! String ||
        port is! int ||
        username is! String ||
        password is! String) {
      throw const TailnetNativeException('invalid_native_result');
    }
    return TailnetNativeStartResult(
      status: _statusFromJson(result),
      proxyHost: host,
      proxyPort: port,
      proxyUsername: username,
      proxyPassword: password,
    );
  } finally {
    for (final pointer in pointers) {
      final length = pointer.length;
      pointer.cast<Uint8>().asTypedList(length + 1).fillRange(0, length + 1, 0);
      malloc.free(pointer);
    }
  }
}

TailnetNodeStatus _statusSync() {
  final library = _openLibrary();
  final call = library.lookupFunction<_NoArgsNative, _NoArgsDart>(
    'ares_ts_status_json',
  );
  final free = library.lookupFunction<_FreeNative, _FreeDart>('ares_ts_free');
  return _statusFromJson(_decodeAndFree(call(), free));
}

void _closeLikeSync(String symbol) {
  final library = _openLibrary();
  final call = library.lookupFunction<_NoArgsNative, _NoArgsDart>(symbol);
  final free = library.lookupFunction<_FreeNative, _FreeDart>('ares_ts_free');
  final result = _decodeAndFree(call(), free);
  if (result['ok'] != true) _throwNativeError(result);
}

void _closeSync() => _closeLikeSync('ares_ts_close');
void _logoutSync() => _closeLikeSync('ares_ts_logout');
