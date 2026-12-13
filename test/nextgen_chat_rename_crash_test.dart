// S2 ares-chat-rename-crash: existing-title rename must not trip
// `framework.dart:6268 '_dependents.isEmpty'`. BASE-portable: BASE symbols only.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/parallel_workspace_fixture.dart';

class _Fixture extends ParallelFixture {
  _Fixture() : super(dashboard: true);

  final rename = <String>[];
  final unexpected = <String>[];
  final bodies = <Map<String, dynamic>>[];
  String saved = '';

  late final MockClient cached = MockClient(_handle);

  @override
  MockClient client() => cached;

  http.Response _ok(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> _handle(http.Request req) async {
    final m = req.method;
    final p = req.url.path;
    if (m == 'GET' && p == '/api/audio/voice-live/status') return _ok({});
    if (m == 'GET' && p == '/api/sessions/stored-1/mutation-snapshot') {
      rename.add('snapshot');
      return _ok({'detail': 'No such API endpoint'}, 404);
    }
    if (m == 'PATCH' && p == '/api/sessions/stored-1') {
      rename.add('patch');
      bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      saved = bodies.last['title'] as String? ?? '';
      return _ok({});
    }
    if (m == 'GET' && p == '/api/sessions/stored-1') {
      rename.add('readback');
      return _ok({'id': 'stored-1', 'title': saved});
    }
    unexpected.add('$m $p');
    return _ok({'detail': 'Unexpected request $m $p'}, 503);
  }
}
void main() {
  Future<_Fixture> pump(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.reset);
    final manager = ConnectionManager(await SharedPreferences.getInstance());
    final f = _Fixture();
    final gateway = ParallelFixtureGateway(f);
    final chat = NgChatController(
      gateway,
      sessionId: 'stored-1',
      title: 'Rename target',
    );
    addTearDown(chat.dispose);
    addTearDown(gateway.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NgScope(
          connManager: manager,
          gateway: gateway,
          connections: [f.connection],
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
    // Bounded pumps: drain startup voice-status GET, never settle the 1s
    // Timer.periodic.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return f;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder dialogField() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(find.text('Rename target'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(dialogField(), findsOneWidget);
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
    );
    await settle(tester);
  }

  AppLocalizations loc(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(AlertDialog)))!;

  testWidgets(
    'existing title Cancel pops without REST and keeps title',
    (tester) async {
      final f = await pump(tester);
      expect(f.unexpected, isEmpty);
      expect(f.rename, isEmpty);
      await openDialog(tester);
      await tapButton(tester, loc(tester).ng_cancel);
      expect(tester.takeException(), isNull);
      expect(f.rename, isEmpty);
      expect(f.unexpected, isEmpty);
      expect(find.text('Rename target'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'existing title Save persists without Flutter assertion',
    (tester) async {
      final f = await pump(tester);
      expect(f.unexpected, isEmpty);
      expect(f.rename, isEmpty);
      await openDialog(tester);
      await tester.enterText(dialogField(), 'Updated rename title');
      await tapButton(tester, loc(tester).ng_save);
      expect(tester.takeException(), isNull);
      expect(f.rename, ['snapshot', 'patch', 'readback']);
      expect(f.bodies, [
        {'title': 'Updated rename title'},
      ]);
      expect(f.unexpected, isEmpty);
      expect(find.text('Updated rename title'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'existing title Save without editing persists without Flutter assertion',
    (tester) async {
      final f = await pump(tester);
      expect(f.unexpected, isEmpty);
      expect(f.rename, isEmpty);
      await openDialog(tester);
      await tapButton(tester, loc(tester).ng_save);
      expect(tester.takeException(), isNull);
      expect(f.rename, ['snapshot', 'patch', 'readback']);
      expect(f.bodies, [
        {'title': 'Rename target'},
      ]);
      expect(f.unexpected, isEmpty);
      expect(find.text('Rename target'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
