import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'managed_server_release.dart';

/// Frozen SSH admission, deliberately separate from gateway credentials.
class ManagedServerHost {
  const ManagedServerHost(this.host, this.port, this.user, this.fingerprint);
  final String host, user, fingerprint;
  final int port;
  String get identity => jsonEncode([host, port, user, fingerprint]);
  void validate() {
    if (!(RegExp(r'^[A-Za-z0-9][A-Za-z0-9.-]{0,252}$').hasMatch(host) ||
            InternetAddress.tryParse(host)?.type == InternetAddressType.IPv6) ||
        !RegExp(r'^[A-Za-z0-9_.-]{1,64}$').hasMatch(user) ||
        !RegExp(r'^SHA256:[A-Za-z0-9+/]{43}$').hasMatch(fingerprint) ||
        port < 1 ||
        port > 65535) {
      throw const FormatException('invalid_ssh_identity');
    }
  }
}

enum ManagedServerState {
  staged,
  readyLoopback,
  refused,
  unknown,
  readbackFailed,
}

class ManagedServerReceipt {
  const ManagedServerReceipt(this.action, this.state, {this.reason});
  final String action;
  final ManagedServerState state;
  final String? reason;
  static ManagedServerReceipt parse(String text, String action) {
    final value = jsonDecode(text) as Map<String, dynamic>;
    if (value['schema'] != 1 ||
        value['action'] != action ||
        value['release'] != managedServerRelease) {
      throw const FormatException('receipt_mismatch');
    }
    final state = switch (value['state']) {
      'staged'
          when value['runtime_describe'] == true &&
              value['chat_bridge_describe'] == true =>
        ManagedServerState.staged,
      'ready_loopback'
          when value['runtime_describe'] == true &&
              value['chat_bridge_describe'] == true &&
              value['sharing_enabled'] == false =>
        ManagedServerState.readyLoopback,
      'refused' => ManagedServerState.refused,
      'staged' || 'ready_loopback' => ManagedServerState.readbackFailed,
      _ => ManagedServerState.unknown,
    };
    // Only allowlisted reason codes, never host prose, commands or diagnostics.
    final reason = value['reason'];
    return ManagedServerReceipt(
      action,
      state,
      reason: reason is String && RegExp(r'^[a-z_]{1,64}$').hasMatch(reason)
          ? reason
          : null,
    );
  }
}

abstract interface class ManagedServerChannel {
  Future<String> execute(
    String operation,
    String action,
    List<int> runner,
    void Function() check,
  );
  void close();
}

typedef ManagedServerConnect =
    Future<ManagedServerChannel> Function(
      ManagedServerHost host,
      String password,
      void Function() check,
    );

/// A narrow exec transport: never exposes a shell or accepts a caller command.
class ManagedServerSsh implements ManagedServerChannel {
  ManagedServerSsh._(this.client);
  final SSHClient client;
  static Future<ManagedServerChannel> connect(
    ManagedServerHost host,
    String password,
    void Function() check,
  ) async {
    host.validate();
    if (password.isEmpty) throw const FormatException('missing_ssh_credential');
    check();
    final socket = await SSHSocket.connect(
      host.host,
      host.port,
      timeout: const Duration(seconds: 8),
    );
    SSHClient? client;
    try {
      check();
      String? secret = password;
      client = SSHClient(
        socket,
        username: host.user,
        onPasswordRequest: () {
          check();
          final reply = secret;
          secret = null;
          return reply;
        },
        onVerifyHostKey: (type, bytes) {
          check();
          return ascii.decode(bytes) == host.fingerprint;
        },
      );
      await client.authenticated.timeout(const Duration(seconds: 10));
      check();
      return ManagedServerSsh._(client);
    } catch (_) {
      client?.close();
      socket.destroy();
      rethrow;
    }
  }

  @override
  Future<String> execute(
    String operation,
    String action,
    List<int> runner,
    void Function() check,
  ) async {
    if (!['stage', 'start', 'receipt'].contains(operation) ||
        !RegExp(r'^[0-9a-f-]{36}$').hasMatch(action)) {
      throw const FormatException('invalid_action');
    }
    check();
    // Script bytes travel on the verified channel, not via curl|sh. The command
    // and arguments are fixed enums/UUIDs. No user URL, prefix, ref or shell text.
    final session = await client.execute(
      'PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin python3 - $operation $action',
    );
    try {
      check();
      final output = session.stdout.fold<List<int>>(<int>[], (bytes, next) {
        if (bytes.length + next.length > 65536) {
          throw const FormatException('oversized_receipt');
        }
        return bytes..addAll(next);
      });
      unawaited(session.stderr.drain<void>());
      check();
      session.write(Uint8List.fromList(runner));
      session.stdin.close();
      final bytes = await output.timeout(const Duration(minutes: 30));
      check();
      return utf8.decode(bytes).trim();
    } finally {
      session.close();
    }
  }

  @override
  void close() => client.close();
}

/// One admission per screen lifetime. Pending actions survive close/disconnect;
/// they are read back, never reissued. A stale owner cannot write to a new host.
class ManagedServerInstaller {
  ManagedServerInstaller({
    required bool Function() isCurrent,
    required String scope,
    ManagedServerConnect? connect,
    Future<List<int>> Function()? download,
  }) : this._(
         isCurrent,
         scope,
         connect ?? ManagedServerSsh.connect,
         download ?? _releaseBytes,
         managedServerInstallerSha256,
       );
  @visibleForTesting
  ManagedServerInstaller.testing({
    required bool Function() isCurrent,
    required String scope,
    required ManagedServerConnect connect,
    required Future<List<int>> Function() download,
    required String expectedDigest,
  }) : this._(isCurrent, scope, connect, download, expectedDigest);
  ManagedServerInstaller._(
    this.isCurrent,
    this.scope,
    this._connect,
    this._download,
    this._expectedDigest,
  );
  final String _expectedDigest;
  final bool Function() isCurrent;
  final String scope;
  final ManagedServerConnect _connect;
  final Future<List<int>> Function() _download;
  ManagedServerChannel? _channel;
  bool _closed = false, _busy = false;
  void check() {
    if (_closed || !isCurrent()) throw StateError('stale_admission');
  }

  void close() {
    _closed = true;
    _channel?.close();
  }

  static Future<List<int>> _releaseBytes() async {
    final client = http.Client();
    try {
      final response = await client
          .send(http.Request('GET', Uri.parse(managedServerInstallerUrl)))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw const FormatException('release_unavailable');
      }
      return await response.stream
          .fold<List<int>>(<int>[], (bytes, chunk) {
            if (bytes.length + chunk.length > 131072) {
              throw const FormatException('release_oversized');
            }
            return bytes..addAll(chunk);
          })
          .timeout(const Duration(seconds: 30));
    } finally {
      client.close();
    }
  }

  Future<ManagedServerReceipt> run({
    required ManagedServerHost host,
    required String password,
    required bool consent,
    String operation = 'stage',
  }) async {
    check();
    host.validate();
    if (!consent ||
        _busy ||
        !['stage', 'start', 'receipt'].contains(operation)) {
      throw StateError('not_admitted');
    }
    _busy = true;
    String? action;
    try {
      final key =
          'ares_managed_server_v1:${sha256.convert(utf8.encode(scope))}';
      final prefs = await SharedPreferences.getInstance();
      check();
      final saved = prefs.getString(key);
      Map<String, dynamic>? prior;
      if (saved != null) prior = jsonDecode(saved) as Map<String, dynamic>;
      if (prior != null && prior['identity'] != host.identity) {
        throw StateError('target_changed');
      }
      if (operation == 'receipt') {
        if (prior == null) throw StateError('missing_action');
        action = prior['action'] as String;
      } else {
        if (prior != null &&
            !(operation == 'start' && prior['state'] == 'staged')) {
          throw StateError('read_receipt_before_retry');
        }
        action = const Uuid().v4();
        check();
        await prefs.setString(
          key,
          jsonEncode({
            'identity': host.identity,
            'action': action,
            'state': 'unknown',
            'operation': operation,
          }),
        );
        check();
        await prefs.reload();
        check();
        final readback =
            jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
        if (readback['action'] != action ||
            readback['identity'] != host.identity) {
          throw StateError('ledger_mismatch');
        }
      }
      final bytes = await _download();
      check();
      if (sha256.convert(bytes).toString() != _expectedDigest) {
        throw const FormatException('digest_mismatch');
      }
      final channel = await _connect(host, password, check);
      _channel = channel;
      try {
        check();
        final text = await channel.execute(operation, action, bytes, check);
        check();
        ManagedServerReceipt receipt;
        try {
          receipt = ManagedServerReceipt.parse(text, action);
        } on FormatException {
          return ManagedServerReceipt(
            action,
            ManagedServerState.readbackFailed,
          );
        } on TypeError {
          return ManagedServerReceipt(
            action,
            ManagedServerState.readbackFailed,
          );
        }
        check();
        await prefs.setString(
          key,
          jsonEncode({
            'identity': host.identity,
            'action': action,
            'state': receipt.state.name,
            'operation': operation,
          }),
        );
        check();
        return receipt;
      } finally {
        channel.close();
        _channel = null;
      }
    } catch (_) {
      if (action == null) rethrow;
      return ManagedServerReceipt(action, ManagedServerState.unknown);
    } finally {
      _busy = false;
    }
  }
}
