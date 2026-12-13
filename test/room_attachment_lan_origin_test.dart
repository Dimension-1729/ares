// Same-origin gateway transport policy; no live host/network access.
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/remote_files_client.dart';

void main() {
  test(
    'explicit HTTP LAN dashboard keeps same-origin attachment streaming',
    () {
      const base = 'http://192.168.68.188:9119';
      final ref = parseTrustedKanbanAttachmentUrl(
        '$base/api/plugins/kanban/attachments/221',
        dashboardBaseUrl: base,
        allowedProfile: 'default',
      );
      expect(ref, isNotNull);
      expect(ref!.profile, 'default');
      expect(ref.endpoint, 'plugins/kanban/attachments/221');
      for (final foreign in [
        'http://192.168.68.189:9119/api/plugins/kanban/attachments/221',
        'http://192.168.68.188:9120/api/plugins/kanban/attachments/221',
        'https://192.168.68.188:9119/api/plugins/kanban/attachments/221',
        'http://hermes.example:9119/api/plugins/kanban/attachments/221',
        '$base/api/plugins/kanban/attachments/221?profile=foreign',
      ]) {
        expect(
          parseTrustedKanbanAttachmentUrl(foreign, dashboardBaseUrl: base),
          isNull,
        );
      }
      expect(
        parseTrustedKanbanAttachmentUrl(
          '$base/api/plugins/kanban/attachments/221',
          dashboardBaseUrl: 'https://192.168.68.188:9119',
        ),
        isNull,
        reason: 'Never downgrade an HTTPS dashboard',
      );
    },
  );
}
