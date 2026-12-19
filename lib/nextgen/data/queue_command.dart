import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../core/services/remote_workspace.dart' show WorkspaceException;
import '../../core/services/slash_command_errors.dart';
import '../../core/services/ws_client.dart' show JsonRpcError;

/// One `submission_id` per unchanged `/queue` draft.
///
/// `prompt.submit` is idempotent by `submission_id`, so a retry after a lost
/// reply must reuse the id of the attempt that may already have been
/// admitted. A new id is minted only once the draft (or the chat it targets)
/// changes, or after the previous attempt was settled.
class NgQueueSubmissionIds {
  NgQueueSubmissionIds({String Function()? newId})
    : _newId = newId ?? (() => const Uuid().v4());

  final String Function() _newId;
  String? _key;
  String? _id;

  static String _keyOf(String scope, String prompt) => '$scope\u0000$prompt';

  /// The id for [prompt] queued into [scope] (the stored chat id).
  String idFor(String scope, String prompt) {
    final key = _keyOf(scope, prompt);
    if (_key != key || _id == null) {
      _key = key;
      _id = _newId();
    }
    return _id!;
  }

  /// Forgets the id once its attempt has a definite outcome (admitted or
  /// refused), so the next, deliberate send of the same text is a new one.
  void settle(String scope, String prompt) {
    if (_key == _keyOf(scope, prompt)) {
      _key = null;
      _id = null;
    }
  }
}

/// The queue request may have reached the gateway but no answer came back.
/// The prompt may already be queued, so the caller must not invite a blind
/// resubmission; a retry of the same draft reuses the same submission id.
bool isQueueDeliveryUnknown(Object error) =>
    error is TimeoutException ||
    (error is JsonRpcError && isSlashDeliveryUnknown(error)) ||
    (error is WorkspaceException && error.socketGone);

/// A `/queue` failure whose message is already written for the user.
class NgQueueCommandError implements Exception {
  const NgQueueCommandError(this.message);

  final String message;

  @override
  String toString() => message;
}
