// Rewinding a turn from Session history must not silently overwrite text
// the user already typed in the composer; the sibling onHandOff path in
// the same view appends instead of clobbering.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_history_owner.dart';
import 'support/pump_chat_updates.dart';

class _NgHistoryGateway extends NextGenGateway {
  _NgHistoryGateway(FakeHistoryBackend backend)
    : _owner = backend.owner,
      super(backend.connection, dashboard: backend.dashboard);

  final RemoteWorkspaceOwner _owner;

  @override
  RemoteWorkspaceOwner get workspace => _owner;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => <String, dynamic>{};
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
  await tester.pump();
}

String _composerText(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const ValueKey('ng-composer-field')))
        .controller!
        .text;

void main() {
  setUp(() {
    // History as a toolbar icon (in the menu by default since 5.4.0).
    SharedPreferences.setMockInitialValues({
      NextGenPreferences.chatToolbarActionsKey: ['history'],
    });
    mockChatImageRecovery();
  });

  testWidgets('a rewind appends to unsent composer text instead of clobbering it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final backend = FakeHistoryBackend();
    addTearDown(backend.close);
    final gateway = _NgHistoryGateway(backend);
    final chat = NgChatController(gateway, sessionId: FakeHistoryBackend.session);
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [backend.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: NgChatView(
            chat: chat,
            onOpenSidebar: () {},
            onNewChat: () {},
          ),
        ),
      ),
    );
    await _settle(tester);

    await tester.enterText(
      find.byKey(const ValueKey('ng-composer-field')),
      'My unsent draft',
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('session-history')));
    await _settle(tester);
    // The fixture transcript: row 7 is the user turn 'Keep this'.
    await tester.tap(find.byKey(const ValueKey('history-message-7')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('history-rewind')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('history-confirm')));
    await _settle(tester);

    expect(
      _composerText(tester),
      'My unsent draft\nKeep this',
      reason: 'the typed draft and the rewound turn must both survive',
    );
  });
}
