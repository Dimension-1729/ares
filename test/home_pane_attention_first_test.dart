// Port of the release/5.1.0 attention-first Home obligation (PR #469) to
// main's NextGen sidebar harness. The classic Home pane ranked sessions
// waiting on the user above idle recency and stated each row's reason; the
// NextGen sessions sidebar must keep that intent after the shell replacement.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/sidebar_attention_first_setting.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:shared_preferences/shared_preferences.dart';

Session _row(String id, double lastActive, {required String title}) => Session(
  id: id,
  title: title,
  model: 'm',
  source: 'desktop',
  messageCount: 2,
  isActive: false,
  preview: '',
  startedAt: 1000,
  lastActive: lastActive,
);

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: 'k1',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

void main() {
  testWidgets(
    'attention-first Home intent: a blocked older chat outranks recent '
    'idle work and states its reason',
    (tester) async {
      // The order is behind "Show chats that need you first" (default off).
      nextGenSidebarAttentionFirst.value = true;
      addTearDown(() => nextGenSidebarAttentionFirst.value = false);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final conn = _conn();
      final gateway = NextGenGateway(conn);
      addTearDown(gateway.dispose);
      final now = DateTime.now().millisecondsSinceEpoch / 1000.0;
      late NgSessionsModel model;
      await tester.pumpWidget(
        MaterialApp(
          theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [conn],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: Builder(
              builder: (context) {
                model = NgSessionsModel(NgScope.of(context))
                  ..sessions = [
                    _row('recent-idle', now - 10, title: 'Recent idle'),
                    _row('old-blocked', now - 600, title: 'Old blocked'),
                  ]
                  ..currentId = null;
                return Scaffold(
                  body: NgSessionsSidebar(
                    model: model,
                    currentSessionId: null,
                    onOpen: (_) {},
                    onNewChat: () {},
                    onDestination: (_) {},
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();
      // Recency alone would list 'Recent idle' first.
      expect(
        tester.getTopLeft(find.text('Recent idle')).dy,
        lessThan(tester.getTopLeft(find.text('Old blocked')).dy),
      );
      gateway.debugRequest(
        GatewayServerRequest.synthetic(
          id: 'approval-home',
          method: 'approval',
          params: {'session_id': 'old-blocked', 'command': 'Review deployment'},
          respond: (_) => false,
        ),
      );
      await tester.pump();
      expect(gateway.needsYou, contains('old-blocked'));
      expect(
        model.attentionOf(
          model.sessions.firstWhere((s) => s.id == 'old-blocked'),
        ),
        NgChatAttention.waiting,
      );
      expect(
        tester.getTopLeft(find.text('Old blocked')).dy,
        lessThan(tester.getTopLeft(find.text('Recent idle')).dy),
        reason:
            'attention-first Home intent must survive the shell replacement',
      );
      expect(find.text('Approval needed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ng-session-old-blocked-reason')),
        findsOneWidget,
      );
    },
  );
}
