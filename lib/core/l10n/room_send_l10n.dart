import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';

/// Presentation-only projection. No server message/detail is accepted here.
/// Codes take priority; only these exact canonical reasons choose other copy.
String localizedRoomSendExplanation(
  AppLocalizations strings,
  int code,
  String? reason,
) => switch (code) {
  -32601 => strings.ng_room_send_unsupported,
  401 || 403 => strings.ng_room_send_denied,
  5124 => strings.ng_room_send_owner_unreachable,
  4123 => strings.ng_room_send_worker_unavailable,
  _ => switch (reason) {
    'runtime_coordination_required' => strings.ng_room_send_runtime_required,
    'permission_denied' ||
    'profile_mismatch' => strings.ng_room_send_account_denied,
    'pending_approval' ||
    'room_approval_pending' => strings.ng_room_send_approval_pending,
    'room_not_found' => strings.ng_room_send_room_missing,
    _ => strings.ng_room_send_unconfirmed,
  },
};

/// Keep the typed outcome, not a formatted string, so a visible error follows
/// locale changes without another RPC or any change to admission/retry state.
@immutable
class RoomSendFailurePresentation {
  const RoomSendFailurePresentation({this.code, this.reason, this.admitted});
  final int? code;
  final String? reason;
  final bool? admitted;

  String localize(AppLocalizations strings) => [
    if (code case final code?)
      strings.ng_room_send_rpc_code(
        localizedRoomSendExplanation(strings, code, reason),
        code,
      ),
    if (admitted == false)
      strings.ng_room_send_not_admitted
    else
      strings.ng_room_send_unknown_kept,
  ].join(' ');
}
