// Opens a tapped workstream session link (#498) on the chat's own
// connection and profile, never another.
import 'package:flutter/material.dart';

import '../../core/screens/bots_screen.dart';
import '../data/session_links.dart';
import '../nextgen_l10n.dart';
import 'nextgen_scope.dart';
import 'widgets.dart';

/// Opens [target] through [open] (the chat list's own session opener) or,
/// in a view without one, as a pushed chat on the same connection and
/// profile. A link for another profile only explains itself; a session the
/// gateway does not serve yet (a running, hidden workstream) says so.
Future<void> ngOpenSessionLink(
  BuildContext context,
  NgSessionLink target, {
  void Function(String sessionId, {String? title})? open,
  Future<NgSessionLinkAvailability> Function(String id)? check,
}) async {
  final scope = NgScope.of(context);
  final gateway = scope.gateway;
  final profile = gateway.profile;
  if (!ngSessionLinkProfileMatches(target.profile, profile)) {
    ngToast(context, ngL.ng_render_session_other_profile(target.profile!));
    return;
  }
  final availability = await (check ?? _check(scope))(target.id);
  if (!context.mounted || !identical(NgScope.of(context).gateway, gateway)) {
    return;
  }
  if (availability == NgSessionLinkAvailability.notAvailable) {
    ngToast(context, ngL.ng_render_session_not_available);
    return;
  }
  if (open != null) {
    open(target.id);
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => NgScope(
        connManager: scope.connManager,
        gateway: gateway,
        connections: scope.connections,
        switchTo: scope.switchTo,
        addGateway: scope.addGateway,
        signOut: scope.signOut,
        reload: scope.reload,
        signInAgain: scope.signInAgain,
        switchServerProfile: scope.switchServerProfile,
        testProfileLoader: scope.testProfileLoader,
        onTurnActivityChanged: scope.onTurnActivityChanged,
        localRuntime: scope.localRuntime,
        useLocalConnection: scope.useLocalConnection,
        child: BotChatPage(
          connection: scope.connection,
          storedId: target.id,
          title: target.id,
          profile: profile ?? '',
          reportActivity: false,
        ),
      ),
    ),
  );
}

Future<NgSessionLinkAvailability> Function(String id) _check(NgScope scope) =>
    (id) => ngCheckSessionLink(scope.gateway.api, id);
