// Long HTML pages are parsed off the UI thread and cached by content, and a
// widget file the gateway cut short says so.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/contributions_page.dart';
import 'package:hermes_android/core/render/plugin_slots.dart';
import 'package:hermes_android/core/render/rich_transcript.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/remote_files_client.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_chat_updates.dart';

const _truncatedNotice =
    'Only the start of this file was read, so the widget may be incomplete.';

SavedConnection _ngConnection(String id) => SavedConnection(
  id: id,
  label: 'Home $id',
  host: '198.51.100.5',
  port: 9119,
  apiKey: 'k',
  desktopGatewayUrl: 'http://198.51.100.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

/// A page of [target] characters whose sections read "Section n".
String _page(int target) {
  final out = StringBuffer(
    '<!doctype html><html><head><title>Report</title></head><body>\n',
  );
  var i = 0;
  while (out.length < target - 40) {
    out.write('<section><h2>Section $i</h2><p>Row $i grew.</p></section>\n');
    i++;
  }
  out.write('</body></html>');
  return out.toString();
}

class _Files extends RemoteFilesClient {
  _Files(this.html, {this.truncated = false})
    : super(dashboard: DashboardClient(host: '198.51.100.5', port: 9119));

  final String html;
  final bool truncated;

  @override
  Future<RemoteTextPreview> readText(String path) async => RemoteTextPreview(
    path: path,
    text: html,
    language: 'html',
    mimeType: 'text/html',
    byteSize: html.length,
    binary: false,
    truncated: truncated,
  );
}

class _Gateway extends NextGenGateway {
  _Gateway(this.files) : super(_ngConnection('c1'));

  final _Files files;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => {};

  @override
  RemoteFilesClient createFilesClient({
    String? sessionId,
    int? maxDownloadBytes,
  }) => files;
}

Future<void> _pumpNg(
  WidgetTester tester,
  NextGenGateway gateway,
  NgChatController chat,
) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      home: NgScope(
        connManager: ConnectionManager(prefs),
        gateway: gateway,
        connections: [gateway.connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: Scaffold(
          body: NgChatView(
            key: ObjectKey(chat),
            chat: chat,
            onOpenSidebar: () {},
            onNewChat: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void _emit(NextGenGateway gateway, String type, [Map<String, dynamic>? data]) =>
    gateway.debugEmit(
      StreamEvent(type: type, data: data ?? const {}, sessionId: 'rt-s'),
    );

/// Lets the background parse of [content] finish in real time, then
/// redraws. The isolate's answer lands in the test zone, so each pump
/// delivers it.
Future<void> _settleParse(WidgetTester tester, String content) async {
  for (var i = 0; i < 200 && !readSandboxedPage(content).ready; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(readSandboxedPage(content).ready, isTrue, reason: 'parse finished');
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(mockChatImageRecovery);
  setUp(() {
    SharedPreferences.setMockInitialValues({'verbose_mode': true});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    resetSandboxedRenderer();
  });
  tearDown(resetSandboxedRenderer);

  test('short pages parse inline; long ones only in the background', () async {
    readSandboxedPage(_page(2000));
    expect(debugInlinePageParses, 1);
    final long = _page(20 * 1024);
    expect(readSandboxedPage(long).ready, isFalse);
    expect(debugInlinePageParses, 1);
    final first = parseSandboxedPage(long);
    final again = parseSandboxedPage(long);
    expect(identical(first, again), isTrue, reason: 'one parse per content');
    final document = await first;
    expect(document?.text, contains('Section 3'));
    expect(debugBackgroundPageParses, 1);
    expect(readSandboxedPage(long).document, same(document));
    await parseSandboxedPage(long);
    expect(debugBackgroundPageParses, 1, reason: 'cached by content');
  });

  testWidgets('NextGen: a streaming 20 KB page is never parsed per token', (
    tester,
  ) async {
    final gateway = _Gateway(_Files(''));
    addTearDown(gateway.dispose);
    final chat = NgChatController(gateway, sessionId: 's')..runtimeId = 'rt-s';
    chat.debugApplyHistory([
      {'role': 'user', 'content': 'page'},
    ]);
    addTearDown(chat.dispose);
    await _pumpNg(tester, gateway, chat);
    final page = _page(20 * 1024);
    _emit(gateway, 'message.start');
    _emit(gateway, 'message.delta', {'text': 'Page:\n\n```html\n'});
    await tester.pump();
    const parts = 10;
    final step = (page.length / parts).ceil();
    var streamed = '';
    for (var at = 0; at < page.length; at += step) {
      final end = at + step > page.length ? page.length : at + step;
      final chunk = page.substring(at, end);
      streamed += chunk;
      _emit(gateway, 'message.delta', {'text': chunk});
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Only the first 8 KB of the stream was parsed on the UI thread, and
    // background parses were not started once per token.
    expect(debugBackgroundPageParses, lessThanOrEqualTo(2));
    final inlineBefore = debugInlinePageParses;
    await _settleParse(tester, streamed.trim());
    expect(find.textContaining('Section 3', findRichText: true), findsWidgets);
    final parses = debugBackgroundPageParses;
    // A rebuild with the same text reuses the cached page.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(debugBackgroundPageParses, parses);
    expect(debugInlinePageParses, inlineBefore);
    _emit(gateway, 'message.complete', {'status': 'complete'});
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a 74 KB widget file loads without a UI-thread parse', (
    tester,
  ) async {
    final page = _page(74 * 1024);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SandboxPreviewCard(
              file: 'report.html',
              readHtml: (_) async => WidgetHtmlSource(page),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Load widget'));
    await tester.pump();
    await _settleParse(tester, page);
    await tester.pump();
    expect(find.textContaining('Section 3', findRichText: true), findsWidgets);
    expect(debugInlinePageParses, 0);
    expect(debugBackgroundPageParses, 1);
    expect(find.text(_truncatedNotice), findsNothing);
  });

  const widgetReply = 'Widget:\n\n::preview{file="w.html"}\n';
  const widgetHtml =
      '<p>Widget body</p><button data-hermes-send="run report">Go</button>';

  testWidgets('NextGen says when the widget file was cut short', (
    tester,
  ) async {
    final gateway = _Gateway(_Files(widgetHtml, truncated: true));
    addTearDown(gateway.dispose);
    final chat = NgChatController(gateway, sessionId: 's')..runtimeId = 'rt-s';
    chat.debugApplyHistory([
      {'role': 'user', 'content': 'show'},
      {'role': 'assistant', 'content': widgetReply},
    ]);
    addTearDown(chat.dispose);
    await _pumpNg(tester, gateway, chat);
    await tester.ensureVisible(find.text('Load widget'));
    await tester.tap(find.text('Load widget'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Widget body'), findsOneWidget);
    expect(find.text(_truncatedNotice), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a whole widget file shows no truncation notice', (tester) async {
    final gateway = _Gateway(_Files(widgetHtml));
    addTearDown(gateway.dispose);
    final chat = NgChatController(gateway, sessionId: 's')..runtimeId = 'rt-s';
    chat.debugApplyHistory([
      {'role': 'user', 'content': 'show'},
      {'role': 'assistant', 'content': widgetReply},
    ]);
    addTearDown(chat.dispose);
    await _pumpNg(tester, gateway, chat);
    await tester.ensureVisible(find.text('Load widget'));
    await tester.tap(find.text('Load widget'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Widget body'), findsOneWidget);
    expect(find.text(_truncatedNotice), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Contributions names only the slot Ares draws', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ContributionsPage(scope: 'c1\u0000')),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('plugin-slots-notes'))).data,
      'reply cards for ::notes',
    );
    expect(reviewedPlugins.single.directive, 'notes');
  });
}
