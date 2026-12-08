import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_voice_composer_adapter.dart';

/// Transport substitution only; rename/archive/history still call ApiClient.
class NgMigrationD2ApiGateway extends NextGenGateway {
  NgMigrationD2ApiGateway(super.connection, this.client);
  final ApiClient client;
  @override
  ApiClient get sessionApi => client;
}

Future<Widget> ngMigrationD2App(
  NextGenGateway gateway,
  Widget child, {
  Brightness brightness = Brightness.light,
}) async {
  final prefs = await SharedPreferences.getInstance();
  return MaterialApp(
    theme: nextGenTheme(brightness, NextGenLook.instance),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: NgScope(
      connManager: ConnectionManager(prefs),
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child: Scaffold(body: child),
    ),
  );
}

Future<void> ngMigrationD2Mount(
  WidgetTester tester,
  NgChatController chat,
) async {
  await tester.pumpWidget(
    await ngMigrationD2App(
      chat.gateway,
      NgChatView(
        chat: chat,
        voiceComposerAdapter: FakeVoiceComposerAdapter(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Locate the actual decorated composer, not a replacement test widget.
Finder ngMigrationD2Composer() => find
    .ancestor(
      of: find.byKey(const ValueKey('ng-composer-field')),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).borderRadius != null,
      ),
    )
    .first;
