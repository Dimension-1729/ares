import '../nextgen_l10n.dart';
import 'shared_chat_bridge.dart';

String ngBridgeErrorMessage(NgBridgeException error) => switch (error.kind) {
  NgBridgeFailure.unsupported => ngL.ng_shared_unavailable,
  NgBridgeFailure.invalid => ngL.ng_shared_protocol_error,
  NgBridgeFailure.stale => ngL.ng_shared_unknown,
  NgBridgeFailure.unknown => ngL.ng_shared_unknown,
  NgBridgeFailure.refused => ngL.ng_shared_refused(
    error.reason ?? 'request_refused',
  ),
};
