import 'package:flutter/material.dart';

import '../../core/capabilities/capability_pages.dart';
import '../../core/capabilities/discover_models.dart';
import 'nextgen_scope.dart';

/// Skills, plugins, connectors and tool backends for the connected profile.
class NgCapabilitiesPage extends StatelessWidget {
  const NgCapabilitiesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final gateway = NgScope.of(context).gateway;
    return CapabilityAdminScreen(
      events: gateway.events,
      admin: gateway.capabilityAdmin(),
      discoverOwner: DiscoverOwnerSnapshot.fromConnection(
        gateway.connection,
        gatewayIdentity: gateway,
        profileOverride: gateway.profile,
      ),
    );
  }
}
