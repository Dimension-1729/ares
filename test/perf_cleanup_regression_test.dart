import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/rich_blocks.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/utils/delivered_files.dart';
import 'package:hermes_android/core/utils/speech_text.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/session_dock.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryCredentialStore implements CredentialStore {
  final Map<String, String> _values = <String, String>{};
  int cacheReads = 0;

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  String? readCached(String key) {
    cacheReads++;
    return _values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}

void main() {
  test(
    'ConnectionManager.getConnections caches parsed entries and invalidates',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = _MemoryCredentialStore();
      final manager = ConnectionManager(
        prefs,
        credentialStore: store,
        nativePushSupported: false,
      );

      for (var i = 0; i < 6; i++) {
        await manager.saveConnection(
          'Server $i',
          '10.0.0.${i + 1}',
          9119 + i,
          'secret-key-$i',
          dashboardUsername: 'user$i',
          dashboardPassword: 'pw$i',
          customHeaders: {'X-Node': 'node-$i'},
        );
      }

      final first = manager.getConnections();
      expect(first, hasLength(6));
      final server2 = first.firstWhere((c) => c.label == 'Server 2');
      expect(server2.apiKey, 'secret-key-2');
      expect(server2.customHeaders, {'X-Node': 'node-2'});

      // Mutating returned list must not corrupt the internal cache.
      first.removeLast();
      final second = manager.getConnections();
      expect(second, hasLength(6));
      expect(
        second.firstWhere((c) => c.label == 'Server 2').apiKey,
        'secret-key-2',
      );

      // Direct preference mutation must immediately bust the cache.
      final raw = List<String>.from(prefs.getStringList('saved_connections')!);
      raw.removeLast();
      await prefs.setStringList('saved_connections', raw);
      expect(manager.getConnections(), hasLength(5));

      // Credential mutation must also bust the cache.
      final encodedFirstId = base64Url
          .encode(utf8.encode(second.first.id))
          .replaceAll('=', '');
      await store.write(
        'connection_credentials_v1.$encodedFirstId',
        jsonEncode({'api_key': 'rotated-key'}),
      );
      expect(manager.getConnections().first.apiKey, 'rotated-key');

      // Cache reuse is an identity contract, not a wall-clock benchmark.
      // Lists remain independently mutable, but unchanged parsed entries are
      // reused. Preference and credential changes above must invalidate them.
      final cached = manager.getConnections();
      final readsBefore = store.cacheReads;
      for (var i = 0; i < 10; i++) {
        final next = manager.getConnections();
        expect(identical(next, cached), isFalse);
        for (var index = 0; index < cached.length; index++) {
          expect(identical(next[index], cached[index]), isTrue);
        }
      }
      // Credentials are still checked on every read so rotation cannot be
      // hidden behind the parsed-connection cache.
      expect(store.cacheReads - readsBefore, 10 * cached.length);
      expect(identical(cached.first, second.first), isFalse);
    },
  );

  testWidgets('typing in NgChatView composer skips full transcript rebuilds', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;

    final client = MockClient((request) async {
      if (request.url.path.endsWith('/api/sessions/s1/messages')) {
        return http.Response(
          jsonEncode({
            'messages': [
              {
                'role': 'assistant',
                'content': 'Here is **Markdown** output with a `snippet`.',
              },
            ],
            'has_more': false,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 200);
    });
    final connection = SavedConnection(
      id: 'c1',
      label: 'Home',
      host: '10.0.0.5',
      port: 9119,
      apiKey: '',
      desktopGatewayUrl: 'http://10.0.0.5:9119',
      singleLogin: true,
      signInMethod: 'none',
      dashboardProxied: true,
    );
    final prefs = await SharedPreferences.getInstance();
    final connections = ConnectionManager(prefs);
    final dashboard = DashboardClient(
      host: '10.0.0.5',
      proxied: true,
      httpClient: client,
    );
    final gateway = NextGenGateway(connection, dashboard: dashboard);
    final chat = NgChatController(gateway, sessionId: 's1')
      ..debugApplyHistory([
        {'role': 'user', 'content': 'Hi'},
        {
          'role': 'assistant',
          'content': 'Here is **Markdown** output with a `snippet`.',
        },
      ]);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        home: NgScope(
          connManager: connections,
          gateway: gateway,
          connections: [gateway.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: Scaffold(
            body: NgChatView(
              chat: chat,
              onOpenSidebar: () {},
              onNewChat: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final dockBefore = tester.widget<NgSessionDock>(find.byType(NgSessionDock));
    final mdBefore = tester.widget<MarkdownBody>(find.byType(MarkdownBody));

    // Enter text repeatedly; only the composer trailing controls rebuild.
    await tester.enterText(find.byType(TextField), 'first draft');
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'first draft updated');
    await tester.pump();

    final dockAfter = tester.widget<NgSessionDock>(find.byType(NgSessionDock));
    final mdAfter = tester.widget<MarkdownBody>(find.byType(MarkdownBody));
    expect(identical(dockBefore, dockAfter), isTrue);
    expect(identical(mdBefore, mdAfter), isTrue);

    final sendButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.arrow_upward_rounded),
        matching: find.byType(IconButton),
      ),
    );
    expect(sendButton.onPressed, isNotNull);

    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    gateway.dispose();
    client.close();
  });

  test('hoisted text and HTML helpers preserve behavior', () {
    final spoken = sanitizeTextForSpeech(
      '# Title\nCheck /tmp/foo/bar.dart and https://example.com!\n\nNext line.',
    );
    expect(spoken, 'Title Check and Next line.');

    final refs = extractDeliveredFileRefs(
      '> quoted paragraph\n[/tmp/a.png](file:///tmp/a.png)',
    );
    expect(refs, isEmpty);
    expect(
      deliveredFilePathFromHref('file:///var/log/out.txt'),
      '/var/log/out.txt',
    );

    final doc = parseSandboxedHtml(
      '<style>@import url(https://evil.test/x); body { behavior: url(x); }</style>'
      '<p>Hello</p><script>alert(1)</script>',
    );
    expect(doc, isNotNull);
    expect(doc!.text, 'Hello');
    expect(doc.droppedActiveContent, isTrue);
    expect(doc.renderHtml.contains('@import'), isFalse);
  });
}
