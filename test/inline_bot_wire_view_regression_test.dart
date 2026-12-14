// This regression intentionally uses only pre-fix public APIs, so it can run
// unchanged against the frozen base as failing-before evidence.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/strict_authority_server.dart';

void main() {
  for (final reopen in [false, true]) {
    testWidgets(
      'tagged bot reply is visible in ordinary chat ${reopen ? 'after reopen' : 'live'}',
      (tester) async {
        final previous = HttpOverrides.current;
        HttpOverrides.global = null;
        SharedPreferences.setMockInitialValues({});
        HermesSignInVault.resetForTesting(MemorySignInSecretStore());
        tester.view.physicalSize = const Size(1100, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        late StrictAuthorityGateway server;
        late NextGenGateway gateway;
        late NgChatController chat;
        var saved = false;
        final messages = <String, List<Map<String, dynamic>>>{
          'source': [
            {'role': 'user', 'content': '@ops help'},
          ],
          'local-1': [
            {'role': 'user', 'content': '@ops help'},
            {'role': 'assistant', 'content': 'Bot result from its own model'},
          ],
        };
        await tester.runAsync(() async {
          server = await StrictAuthorityGateway.start(
            handler: (method, params) => method == 'profiles.list'
                ? {
                    'profiles': [
                      {'name': 'work'},
                      {'name': 'ops', 'display_name': 'Operations'},
                    ],
                  }
                : null,
            http: (request) {
              final parts = request.uri.pathSegments;
              if (parts.length >= 4 &&
                  parts[1] == 'sessions' &&
                  parts[3] == 'messages') {
                return (
                  200,
                  {'messages': saved ? messages[parts[2]] ?? [] : []},
                );
              }
              return null;
            },
          );
          gateway = NextGenGateway(server.connection(profile: 'work'));
          gateway.start();
          await gateway.connected();
          chat = NgChatController(gateway, sessionId: 'source');
          await chat.open();
          await chat.send('@ops help', submissionId: 'visible');
          // Only a real captured bot submit earns a reply from the fixture.
          for (final submit
              in server
                  .calls('prompt.submit')
                  .where((p) => p['profile'] == 'ops')) {
            final id = submit['session_id'] as String;
            server.emit('message.start', sessionId: id);
            server.emit(
              'message.delta',
              sessionId: id,
              payload: {'text': 'Bot result from its own model'},
            );
          }
          await Future<void>.delayed(const Duration(milliseconds: 40));
          if (reopen) {
            saved = true;
            chat.dispose();
            // Let the old owner's best-effort stop finish before reopening.
            await Future<void>.delayed(const Duration(milliseconds: 60));
            chat = NgChatController(gateway, sessionId: 'source');
            await chat.open();
          }
        });
        final manager = ConnectionManager(
          await SharedPreferences.getInstance(),
        );
        try {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: preferredSupportedLocales(),
              theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
              builder: (_, child) => NgLocalizationScope(child: child!),
              home: NgScope(
                connManager: manager,
                gateway: gateway,
                connections: [gateway.connection],
                switchTo: (_) async {},
                addGateway: () async {},
                signOut: (_) async {},
                reload: () async {},
                signInAgain: () async {},
                child: Scaffold(body: NgChatView(chat: chat)),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(find.text('Bot result from its own model'), findsOneWidget);
          expect(find.text('Operations'), findsOneWidget);
          if (!reopen) {
            expect(
              find.byKey(const ValueKey('agent-status-working')),
              findsOneWidget,
            );
          }
          expect(server.refused, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(() async {
            chat.dispose();
            await Future<void>.delayed(const Duration(milliseconds: 60));
            gateway.dispose();
            await server.close();
          });
          HermesSignInVault.resetForTesting();
          HttpOverrides.global = previous;
        }
      },
    );
  }
}
