// #498: `@session:<id>` chips and `conduit://session/<id>` links in replies
// open the session on the chat's own connection and profile only; another
// profile shows a message and never switches; a session the gateway does not
// serve yet says "not available yet"; malformed links do nothing. The
// "Open session links in chat" switch (default on, persisted) turns it all
// off, back to plain text, live in both directions.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/session_links.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/render_settings.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/settings_fixture.dart';

final _en = lookupAppLocalizations(const Locale('en'));

TapGestureRecognizer? _link(WidgetTester tester, String label) {
  TapGestureRecognizer? found;
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    rich.text.visitChildren((span) {
      if (span is TextSpan &&
          span.recognizer is TapGestureRecognizer &&
          span.text == label) {
        found = span.recognizer as TapGestureRecognizer;
      }
      return true;
    });
  }
  return found;
}

String _shown(WidgetTester tester) => [
  for (final rich in tester.widgetList<RichText>(find.byType(RichText)))
    rich.text.toPlainText(),
].join('\n');

class _Harness {
  _Harness({
    String? profile = 'default',
    this.status = 200,
    this.body =
        '{"messages":[{"id":"w1","role":"assistant","content":"Live"}]}',
  }) {
    connection = SavedConnection(
      id: 'c1',
      label: 'Home',
      host: '127.0.0.1',
      port: 9,
      apiKey: '',
      desktopGatewayUrl: 'http://127.0.0.1:9',
      singleLogin: true,
      signInMethod: 'none',
      gatewayProfile: profile,
    );
    final dashboard = DashboardClient(
      host: '127.0.0.1',
      port: 9,
      proxied: true,
      httpClient: MockClient((request) async {
        requests.add(request.url);
        return http.Response(body, status);
      }),
    );
    gateway = NextGenGateway(connection, dashboard: dashboard);
    chat = NgChatController(gateway, sessionId: 'bot');
  }

  late final SavedConnection connection;
  late final NextGenGateway gateway;
  late final NgChatController chat;
  final requests = <Uri>[];
  final opened = <String>[];
  int status;
  String body;

  Iterable<Uri> probes(String id) =>
      requests.where((u) => u.path.endsWith('/sessions/$id/messages'));

  Future<void> show(
    WidgetTester tester,
    String content, {
    bool withOpener = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    chat.debugApplyHistory([
      {'role': 'assistant', 'id': 'a1', 'content': content},
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NgScope(
            connManager: ConnectionManager(prefs),
            gateway: gateway,
            connections: [connection],
            switchTo: (_) async => fail('must never switch connection'),
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            switchServerProfile: (_) async => fail('must never switch profile'),
            child: NgChatView(
              chat: chat,
              onOpenSessionId: withOpener
                  ? (id, {title}) => opened.add(id)
                  : null,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final recognizer = _link(tester, label);
    expect(recognizer, isNotNull, reason: label);
    recognizer!.onTap!();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    chat.dispose();
    gateway.stop();
    gateway.dispose();
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenSessionLinksInChat.value = true;
  });
  tearDown(() => nextGenSessionLinksInChat.value = true);

  group('parser', () {
    test('accepts conduit session links with an optional profile', () {
      expect(ngParseSessionLink('conduit://session/local-1'), (
        id: 'local-1',
        profile: null,
      ));
      expect(ngParseSessionLink('conduit://session/a.b_c-1?profile=work'), (
        id: 'a.b_c-1',
        profile: 'work',
      ));
    });

    test('rejects other schemes and malformed ids or queries', () {
      for (final href in [
        null,
        'https://example.com/session/x',
        'conduit://session/',
        'conduit://session/../other',
        'conduit://session/./x',
        'conduit://session/a..b',
        'conduit://session/local-1/extra',
        'conduit://session/local-1#frag',
        'conduit://session/local-1?x=1',
        'conduit://session/local-1?profile=a&profile=b',
        'conduit://session/local-1?profile=../x',
        'conduit://session/local%2F1',
        'conduit://user@session/local-1',
        'conduit://session:99/local-1',
        'conduit://evil.example/local-1',
        'conduit://session/${'a' * 129}',
      ]) {
        expect(ngParseSessionLink(href), isNull, reason: href);
      }
    });

    test('profile matching treats no profile and default as here', () {
      expect(ngSessionLinkProfileMatches(null, 'work'), isTrue);
      expect(ngSessionLinkProfileMatches('default', null), isTrue);
      expect(ngSessionLinkProfileMatches('default', 'default'), isTrue);
      expect(ngSessionLinkProfileMatches('work', 'work'), isTrue);
      expect(ngSessionLinkProfileMatches('work', null), isFalse);
      expect(ngSessionLinkProfileMatches('default', 'work'), isFalse);
    });

    test('chips only outside words and code', () {
      String html(String src) =>
          md.markdownToHtml(src, inlineSyntaxes: [NgSessionChipSyntax()]);
      expect(html('see @session:w5'), contains('href="conduit://session/w5"'));
      expect(html('mail@session:w5'), isNot(contains('href')));
      expect(html('`@session:w5`'), isNot(contains('href')));
    });
  });

  group('preference', () {
    test('defaults on and persists across a restart', () async {
      final prefs = await SharedPreferences.getInstance();
      nextGenSessionLinksInChat.value = false;
      NextGenPreferences.load(prefs);
      expect(nextGenSessionLinksInChat.value, isTrue);
      await NgSessionLinksPreference.set(prefs, false);
      expect(prefs.getBool(NgSessionLinksPreference.storageKey), isFalse);
      nextGenSessionLinksInChat.value = true;
      NextGenPreferences.load(prefs);
      expect(nextGenSessionLinksInChat.value, isFalse);
    });
  });

  group('chat', () {
    const reply =
        '[Open W5](conduit://session/local-123?profile=default) '
        '@session:local-123';

    testWidgets('chip and link open the session on this profile', (
      tester,
    ) async {
      final h = _Harness();
      await h.show(tester, reply);
      await h.tap(tester, 'Open W5');
      await h.tap(tester, '@session:local-123');
      expect(h.opened, ['local-123', 'local-123']);
      expect(h.probes('local-123'), hasLength(2));
      expect(
        h
            .probes('local-123')
            .every((u) => u.queryParameters['profile'] == 'default'),
        isTrue,
      );
      await h.dispose(tester);
    });

    testWidgets('another profile shows a message and opens nothing', (
      tester,
    ) async {
      final h = _Harness();
      await h.show(tester, '[Open W6](conduit://session/w6?profile=work)');
      await h.tap(tester, 'Open W6');
      expect(h.opened, isEmpty);
      expect(h.requests, isEmpty);
      expect(find.byType(BotChatPage), findsNothing);
      expect(
        find.text(_en.ng_render_session_other_profile('work')),
        findsOneWidget,
      );
      await h.dispose(tester);
    });

    testWidgets('a session the gateway does not serve yet says so', (
      tester,
    ) async {
      final missing = _Harness(status: 404, body: '{"detail":"not found"}');
      await missing.show(tester, '@session:hidden-1');
      await missing.tap(tester, '@session:hidden-1');
      expect(missing.opened, isEmpty);
      expect(find.text(_en.ng_render_session_not_available), findsOneWidget);
      await missing.dispose(tester);

      final empty = _Harness(body: '{"messages":[]}');
      await empty.show(tester, '@session:hidden-2');
      await empty.tap(tester, '@session:hidden-2');
      expect(empty.opened, isEmpty);
      expect(find.text(_en.ng_render_session_not_available), findsOneWidget);
      await empty.dispose(tester);
    });

    testWidgets('a check that cannot be made still opens the chat', (
      tester,
    ) async {
      final h = _Harness(status: 503, body: 'busy');
      await h.show(tester, '@session:w7');
      await h.tap(tester, '@session:w7');
      expect(h.opened, ['w7']);
      await h.dispose(tester);
    });

    testWidgets('without an opener it pushes the same connection and profile', (
      tester,
    ) async {
      final h = _Harness(profile: 'work');
      await h.show(tester, '@session:w8', withOpener: false);
      await h.tap(tester, '@session:w8');
      await tester.pump(const Duration(milliseconds: 400));
      final page = tester.widget<BotChatPage>(find.byType(BotChatPage));
      expect(page.storedId, 'w8');
      expect(page.profile, 'work');
      expect(page.connection.id, 'c1');
      expect(page.reportActivity, isFalse);
      await h.dispose(tester);
    });

    testWidgets('off renders plain text and inert links; flips live', (
      tester,
    ) async {
      final h = _Harness();
      await h.show(tester, reply);
      expect(_link(tester, '@session:local-123'), isNotNull);

      nextGenSessionLinksInChat.value = false;
      await tester.pump();
      expect(_link(tester, '@session:local-123'), isNull);
      expect(_shown(tester), contains('@session:local-123'));
      // The Markdown link stays a link but opens nothing, as before.
      final link = _link(tester, 'Open W5');
      expect(link, isNotNull);
      link!.onTap!();
      await tester.pump();
      await tester.pump();
      expect(h.opened, isEmpty);
      expect(h.requests, isEmpty);

      nextGenSessionLinksInChat.value = true;
      await tester.pump();
      await h.tap(tester, '@session:local-123');
      expect(h.opened, ['local-123']);
      await h.dispose(tester);
    });

    testWidgets('flips live in the separate-bubbles layout too', (
      tester,
    ) async {
      nextGenSeparateReplyBubbles.value = true;
      addTearDown(() => nextGenSeparateReplyBubbles.value = false);
      final h = _Harness();
      await h.show(tester, reply);
      expect(_link(tester, '@session:local-123'), isNotNull);

      nextGenSessionLinksInChat.value = false;
      await tester.pump();
      expect(_link(tester, '@session:local-123'), isNull);
      expect(_shown(tester), contains('@session:local-123'));

      nextGenSessionLinksInChat.value = true;
      await tester.pump();
      expect(_link(tester, '@session:local-123'), isNotNull);
      await h.dispose(tester);
    });
  });

  group('settings', () {
    testWidgets('switch toggles and persists; search finds it', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);

      await tester.pumpWidget(fixture.app(category: SettingsCategory.chat));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final toggle = find.byKey(const ValueKey('ng-session-links-setting'));
      // The Chat page is longer than this window; the scroll needs a frame.
      await tester.ensureVisible(toggle);
      await tester.pump();
      expect(toggle.hitTestable(), findsOneWidget);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
      await tester.tap(toggle);
      await tester.pump();
      expect(nextGenSessionLinksInChat.value, isFalse);
      expect(prefs.getBool(NgSessionLinksPreference.storageKey), isFalse);
      await tester.tap(toggle);
      await tester.pump();
      expect(nextGenSessionLinksInChat.value, isTrue);
      expect(prefs.getBool(NgSessionLinksPreference.storageKey), isTrue);

      await tester.pumpWidget(fixture.app());
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.enterText(find.byType(TextField).first, 'session links');
      await tester.pump();
      expect(find.text('Open session links in chat'), findsWidgets);
    });

    testWidgets('no overflow at 320 px with 2x text', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 900),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: NgSessionLinksSetting(prefs: prefs),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
