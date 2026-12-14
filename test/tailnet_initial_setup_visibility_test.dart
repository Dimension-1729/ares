// Acceptance probe, intentionally RED on 16844f28. Not part of test/ until
// the bootstrap ownership/API extension is approved and implemented.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/connect_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Credentials implements CredentialStore {
  final values = <String, String>{};
  @override
  String? readCached(String key) => values[key];
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  testWidgets('fresh setup exposes Tailscale beside Cloudflare', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final manager = ConnectionManager(
      await SharedPreferences.getInstance(),
      credentialStore: _Credentials(),
    );
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      home: NgConnectScreen(connManager: manager, onConnected: (_) {}),
    ));
    await tester.pump();
    final context = tester.element(find.byType(NgConnectScreen));
    final strings = AppLocalizations.of(context)!;
    expect(manager.getConnections(), isEmpty);
    expect(find.text(strings.ng_behind_cloudflare_access), findsOneWidget);
    expect(find.text(strings.tailnet_title), findsOneWidget);
  });
}
