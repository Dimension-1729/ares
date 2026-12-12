// Host browser page: what it shows for each server state, how it polls, and
// that nothing reaches the host's browser unless Control is on.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/ui/host_browser_page.dart';
import 'package:image/image.dart' as img;

const _ready = HostBrowserStatus(
  installed: true,
  configured: true,
  reachable: true,
  browserRunning: true,
  input: true,
  keys: {'Enter', 'Tab', 'Escape', 'ArrowDown'},
  maxText: 10,
);

const _tabA = HostBrowserTab(
  id: 'tab-a',
  owner: 'profile',
  url: 'https://example.com/',
  title: 'Example Domain',
);
const _tabB = HostBrowserTab(
  id: 'tab-b',
  owner: 'profile',
  url: 'https://example.org/b',
  title: '',
);

final Uint8List _png = Uint8List.fromList(
  img.encodePng(img.Image(width: 8, height: 4)),
);

class _FakeSetup implements HostBrowserSetup {
  int installs = 0;
  Object? error;
  void Function()? onInstall;

  @override
  Future<void> install() async {
    installs++;
    if (error != null) throw error!;
    onInstall?.call();
  }
}

class _FakeHost implements HostBrowserSource {
  HostBrowserStatus current = _ready;
  List<HostBrowserTab> open = [_tabA];
  int version = 1;
  Object? statusError;
  Object? frameError;
  Object? inputError;
  Completer<void>? holdFrame;

  int statusCalls = 0;
  int tabCalls = 0;
  final frameCalls = <({String tab, String? etag, int width})>[];
  final inputs = <(String, HostBrowserInput)>[];

  @override
  Future<HostBrowserStatus> status() async {
    statusCalls++;
    if (statusError != null) throw statusError!;
    return current;
  }

  @override
  Future<List<HostBrowserTab>> tabs() async {
    tabCalls++;
    return List.of(open);
  }

  @override
  Future<HostBrowserFrame?> frame(
    HostBrowserTab tab, {
    String? etag,
    required int width,
  }) async {
    frameCalls.add((tab: tab.id, etag: etag, width: width));
    await holdFrame?.future;
    if (frameError != null) throw frameError!;
    final tag = '"v$version"';
    if (etag == tag) return null;
    return HostBrowserFrame(bytes: _png, etag: tag, width: 1280, height: 640);
  }

  @override
  Future<void> input(HostBrowserTab tab, HostBrowserInput input) async {
    inputs.add((tab.id, input));
    if (inputError != null) throw inputError!;
    version++;
  }
}

Widget _app(
  Widget home, {
  Locale locale = const Locale('en'),
  GlobalKey<NavigatorState>? navigator,
}) => MaterialApp(
  navigatorKey: navigator,
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (_, child) => NgLocalizationScope(child: child!),
  home: home,
);

Future<void> _show(WidgetTester tester, _FakeHost host) async {
  await tester.pumpWidget(_app(NgHostBrowserPage(source: host)));
  await tester.pump();
  await tester.pump();
}

/// Unmounts the page so its poll timer is gone before the test ends.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

Finder _key(String name) => find.byKey(ValueKey(name));

/// Lets a snackbar run its course (in, shown, out) so the next one is the
/// only one on screen.
Future<void> _toastGone(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  testWidgets('a server without the plugin explains itself and does not poll', (
    tester,
  ) async {
    final host = _FakeHost()..current = HostBrowserStatus.notInstalled;
    Uri? opened;
    await tester.pumpWidget(
      _app(
        NgHostBrowserPage(source: host, openGuide: (url) async => opened = url),
      ),
    );
    await tester.pump();
    expect(_key('host-browser-not-installed'), findsOneWidget);
    expect(find.textContaining('ares_browser_view'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(host.statusCalls, 1);
    expect(host.tabCalls, 0);

    await tester.tap(find.text('Open the setup guide'));
    await tester.pump();
    expect(opened.toString(), hostBrowserGuideUrl);

    host.current = _ready;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(_key('host-browser-frame'), findsOneWidget);
    await _close(tester);
  });

  testWidgets(
    'an unconfigured or unreachable browser says which, and rechecks',
    (tester) async {
      final host = _FakeHost()
        ..current = const HostBrowserStatus(installed: true);
      await _show(tester, host);
      expect(_key('host-browser-not-configured'), findsOneWidget);
      expect(find.textContaining('CAMOFOX_URL'), findsOneWidget);

      host.current = const HostBrowserStatus(installed: true, configured: true);
      await tester.pump(NgHostBrowserPage.statusRetry);
      await tester.pump();
      expect(_key('host-browser-unreachable'), findsOneWidget);
      expect(host.tabCalls, 0);

      host.current = _ready;
      await tester.pump(NgHostBrowserPage.statusRetry);
      await tester.pump();
      await tester.pump();
      expect(_key('host-browser-frame'), findsOneWidget);
      await _close(tester);
    },
  );

  testWidgets('no open page is an honest empty state that keeps looking', (
    tester,
  ) async {
    final host = _FakeHost()..open = [];
    await _show(tester, host);
    expect(_key('host-browser-no-tabs'), findsOneWidget);
    expect(host.frameCalls, isEmpty);

    host.open = [_tabA];
    await tester.pump(NgHostBrowserPage.tabsPoll);
    await tester.pump();
    await tester.pump();
    expect(_key('host-browser-frame'), findsOneWidget);
    expect(find.text('Example Domain'), findsOneWidget);
    expect(find.text('https://example.com/'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a hard failure stops polling until Try again', (tester) async {
    final host = _FakeHost()..statusError = const DashboardHttpException(401);
    await _show(tester, host);
    expect(_key('host-browser-error'), findsOneWidget);
    expect(find.text('HTTP 401'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(host.statusCalls, 1);

    host.statusError = null;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(_key('host-browser-frame'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('polling sends the last tag and eases off while unchanged', (
    tester,
  ) async {
    final host = _FakeHost();
    await _show(tester, host);
    expect(host.frameCalls.single.etag, isNull);

    await tester.pump(NgHostBrowserPage.fastPoll);
    await tester.pump();
    expect(host.frameCalls.length, 2);
    expect(host.frameCalls.last.etag, '"v1"');

    // Unchanged: the next read waits longer than the fast rate.
    await tester.pump(NgHostBrowserPage.fastPoll);
    await tester.pump();
    expect(host.frameCalls.length, 2);
    await tester.pump(NgHostBrowserPage.slowPoll);
    await tester.pump();
    final settled = host.frameCalls.length;
    expect(settled, greaterThan(2));

    // Never slower than the slow rate, and a change is picked up.
    host.version = 2;
    await tester.pump(NgHostBrowserPage.slowPoll);
    await tester.pump();
    expect(host.frameCalls.length, greaterThan(settled));
    await tester.pump(NgHostBrowserPage.slowPoll);
    await tester.pump();
    expect(host.frameCalls.last.etag, '"v2"');
    await _close(tester);
  });

  testWidgets('polling stops off screen, in the background and on close', (
    tester,
  ) async {
    final host = _FakeHost();
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(NgHostBrowserPage(source: host), navigator: navigator),
    );
    await tester.pump();
    await tester.pump();
    final shown = host.frameCalls.length;
    expect(shown, greaterThan(0));

    // Covered by another route.
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    final covered = host.frameCalls.length;
    await tester.pump(const Duration(seconds: 20));
    expect(host.frameCalls.length, covered);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.pump(NgHostBrowserPage.slowPoll);
    await tester.pump();
    final back = host.frameCalls.length;
    expect(back, greaterThan(covered));

    // App in the background.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    final paused = host.frameCalls.length;
    await tester.pump(const Duration(seconds: 20));
    expect(host.frameCalls.length, paused);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(host.frameCalls.length, greaterThan(paused));

    await _close(tester);
    final closed = host.frameCalls.length;
    await tester.pump(const Duration(seconds: 20));
    expect(host.frameCalls.length, closed);
  });

  testWidgets('a reply that lands after the page closed is dropped', (
    tester,
  ) async {
    final host = _FakeHost()..holdFrame = Completer<void>();
    await _show(tester, host);
    expect(host.frameCalls.length, 1);
    await tester.pumpWidget(const SizedBox());
    host.holdFrame!.complete();
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
    expect(host.frameCalls.length, 1);
  });

  testWidgets('watch-only by default: touching the picture sends nothing', (
    tester,
  ) async {
    final host = _FakeHost();
    await _show(tester, host);
    expect(tester.widget<Switch>(_key('host-browser-control')).value, isFalse);
    expect(_key('host-browser-touch'), findsNothing);
    expect(_key('host-browser-text'), findsNothing);
    await tester.tap(_key('host-browser-frame'));
    await tester.drag(_key('host-browser-frame'), const Offset(0, -60));
    await tester.pump();
    expect(host.inputs, isEmpty);
    expect(find.textContaining('Watching only'), findsOneWidget);
    await _close(tester);
  });

  testWidgets(
    'with Control on, a tap is a click at that fraction of the page',
    (tester) async {
      final host = _FakeHost();
      await _show(tester, host);
      await tester.tap(_key('host-browser-control'));
      await tester.pump();
      expect(find.textContaining('Hermes may be using it'), findsOneWidget);

      final box = tester.getRect(_key('host-browser-touch'));
      final before = host.frameCalls.length;
      await tester.tapAt(
        Offset(box.left + box.width * 0.25, box.top + box.height * 0.5),
      );
      // Remote taps wait for double-tap/pinch disambiguation.
      await tester.pump(const Duration(milliseconds: 320));
      final (tab, input) = host.inputs.single;
      expect(tab, 'tab-a');
      expect(input, isA<HostBrowserClick>());
      final click = input as HostBrowserClick;
      expect(click.x, closeTo(0.25, 0.01));
      expect(click.y, closeTo(0.5, 0.01));

      // The picture is read again straight away, on no timer, to show the
      // result.
      await tester.pump();
      expect(host.frameCalls.length, greaterThan(before));
      await _close(tester);
    },
  );

  testWidgets('dragging the picture up scrolls the page down, in page pixels', (
    tester,
  ) async {
    final host = _FakeHost();
    await _show(tester, host);
    await tester.tap(_key('host-browser-control'));
    await tester.pump();
    final box = tester.getRect(_key('host-browser-touch'));
    await tester.dragFrom(box.center, Offset(0, -box.height / 4));
    await tester.pump();
    final scroll = host.inputs.single.$2 as HostBrowserScroll;
    // A quarter of the picture's height is about a quarter of the 640 px page
    // (less the drag slop the gesture needs to start).
    expect(scroll.dy, inInclusiveRange(100, 160));
    await _close(tester);
  });

  testWidgets('text, keys, history and the address bar send typed inputs', (
    tester,
  ) async {
    final host = _FakeHost();
    await _show(tester, host);
    await tester.tap(_key('host-browser-control'));
    await tester.pump();

    await tester.ensureVisible(_key('host-browser-send-text'));
    await tester.pump();
    await tester.enterText(_key('host-browser-text'), 'hello wonderful world');
    await tester.tap(_key('host-browser-send-text'));
    await tester.pump();
    // Capped at what the plugin said one call may type.
    expect((host.inputs.last.$2 as HostBrowserType).text, 'hello wond');
    expect(
      tester.widget<TextField>(_key('host-browser-text')).controller!.text,
      isEmpty,
    );
    final sent = host.inputs.length;
    await tester.tap(_key('host-browser-send-text'));
    await tester.pump();
    expect(host.inputs.length, sent, reason: 'empty text sends nothing');

    await tester.ensureVisible(_key('host-browser-key-Enter'));
    await tester.tap(_key('host-browser-key-Enter'));
    await tester.pump();
    expect((host.inputs.last.$2 as HostBrowserPress).key, 'Enter');
    // Only keys the plugin accepts are offered.
    expect(_key('host-browser-key-ArrowDown'), findsOneWidget);
    expect(_key('host-browser-key-Backspace'), findsNothing);
    expect(_key('host-browser-key-ArrowUp'), findsNothing);

    await tester.ensureVisible(_key('host-browser-reload'));
    await tester.pump();
    await tester.tap(_key('host-browser-back'));
    await tester.pump();
    await tester.tap(_key('host-browser-reload'));
    await tester.pump();
    expect(
      host.inputs
          .map((i) => i.$2)
          .whereType<HostBrowserHistoryMove>()
          .map((m) => m.move),
      [HostBrowserHistory.back, HostBrowserHistory.refresh],
    );

    await tester.ensureVisible(_key('host-browser-address'));
    await tester.pump();
    expect(
      tester.widget<TextField>(_key('host-browser-address')).controller!.text,
      'https://example.com/',
    );
    await tester.enterText(_key('host-browser-address'), '  example.org  ');
    await tester.tap(_key('host-browser-go'));
    await tester.pump();
    expect((host.inputs.last.$2 as HostBrowserNavigate).url, 'example.org');
    await _close(tester);
  });

  testWidgets('a refused address, a refused input and a closed tab are said', (
    tester,
  ) async {
    final host = _FakeHost();
    await _show(tester, host);
    await tester.tap(_key('host-browser-control'));
    await tester.pump();

    host.inputError = const HostBrowserException(400, 'only http and https');
    await tester.ensureVisible(_key('host-browser-go'));
    await tester.pump();
    await tester.enterText(_key('host-browser-address'), 'file:///etc/passwd');
    await tester.tap(_key('host-browser-go'));
    await tester.pump();
    await tester.pump();
    expect(
      find.text('Only web addresses (http or https) can be opened.'),
      findsOneWidget,
    );
    await _toastGone(tester);

    host.inputError = const HostBrowserException(409, 'nothing to click');
    await tester.ensureVisible(_key('host-browser-touch'));
    await tester.pump();
    await tester.tap(_key('host-browser-touch'));
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump();
    expect(find.text("The browser didn't accept that."), findsOneWidget);
    await _toastGone(tester);

    host
      ..inputError = const HostBrowserException(404, 'gone')
      ..open = [];
    await tester.tap(_key('host-browser-touch'));
    await tester.pump(const Duration(milliseconds: 320));
    await tester.pump();
    expect(find.text('That page was closed.'), findsOneWidget);
    await tester.pump();
    await tester.pump();
    expect(_key('host-browser-no-tabs'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a tab closed under the viewer falls back to the list', (
    tester,
  ) async {
    final host = _FakeHost()..open = [_tabA, _tabB];
    await _show(tester, host);
    expect(find.text('Example Domain'), findsOneWidget);

    host
      ..open = [_tabB]
      ..frameError = const HostBrowserException(404, 'gone');
    await tester.pump(NgHostBrowserPage.fastPoll);
    await tester.pump();
    // The list is read again soon, never in a tight loop.
    final asked = host.frameCalls.length;
    await tester.pump();
    await tester.pump();
    expect(host.frameCalls.length, asked);
    host.frameError = null;
    await tester.pump(NgHostBrowserPage.afterClose);
    await tester.pump();
    await tester.pump(NgHostBrowserPage.afterClose);
    await tester.pump();
    // The remaining page has no title: it gets a name, never a blank.
    expect(find.text('Untitled page'), findsOneWidget);
    expect(find.text('https://example.org/b'), findsOneWidget);
    expect(host.frameCalls.last.tab, 'tab-b');
    await _close(tester);
  });

  testWidgets('several pages: the picker switches and starts a fresh picture', (
    tester,
  ) async {
    final host = _FakeHost()..open = [_tabA, _tabB];
    await _show(tester, host);
    await tester.tap(_key('host-browser-tabs'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'Untitled page'),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    expect(host.frameCalls.last.tab, 'tab-b');
    expect(host.frameCalls.last.etag, isNull);
    expect(find.text('https://example.org/b'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a browser that stops answering goes back to the status check', (
    tester,
  ) async {
    final host = _FakeHost();
    await _show(tester, host);
    final checks = host.statusCalls;
    host
      ..frameError = const HostBrowserException(503, 'not reachable')
      ..current = const HostBrowserStatus(installed: true, configured: true);
    await tester.pump(NgHostBrowserPage.fastPoll);
    await tester.pump();
    await tester.pump(NgHostBrowserPage.statusRetry);
    await tester.pump();
    expect(host.statusCalls, greaterThan(checks));
    expect(_key('host-browser-unreachable'), findsOneWidget);
    await _close(tester);
  });

  for (final locale in const [Locale('en'), Locale('ar'), Locale('de')]) {
    testWidgets('fits a 320 px phone at 2x text in $locale, controls open', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final host = _FakeHost()..open = [_tabA, _tabB];
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2),
            ),
            child: NgHostBrowserPage(source: host),
          ),
          locale: locale,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(_key('host-browser-control'));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      // The controls sit below the picture: scroll through all of them.
      await tester.scrollUntilVisible(
        _key('host-browser-key-Enter'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_key('host-browser-text'), findsOneWidget);
      await _close(tester);
      // ngL is a global: leave English behind for the next test.
      await tester.pumpWidget(_app(const SizedBox()));
    });
  }

  group('install on the server', () {
    testWidgets('the button asks first, installs, then shows the browser', (
      tester,
    ) async {
      final host = _FakeHost()..current = HostBrowserStatus.notInstalled;
      final setup = _FakeSetup()..onInstall = () => host.current = _ready;
      await tester.pumpWidget(
        _app(NgHostBrowserPage(source: host, setup: setup)),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(_key('host-browser-install'));
      await tester.pumpAndSettle();
      // Nothing is installed until the user agrees.
      expect(setup.installs, 0);
      expect(find.textContaining('github.com/rusty4444/ares'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(setup.installs, 0);

      await tester.tap(_key('host-browser-install'));
      await tester.pumpAndSettle();
      await tester.tap(_key('host-browser-install-confirm'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(setup.installs, 1);
      expect(_key('host-browser-not-installed'), findsNothing);
      expect(_key('host-browser-frame'), findsOneWidget);
      await _close(tester);
    });

    testWidgets(
      'installed on a server that loads plugins only at start: restart prompt',
      (tester) async {
        final host = _FakeHost()..current = HostBrowserStatus.notInstalled;
        final setup = _FakeSetup();
        var opened = 0;
        await tester.pumpWidget(
          _app(
            NgHostBrowserPage(
              source: host,
              setup: setup,
              openHost: () => opened++,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        await tester.tap(_key('host-browser-install'));
        await tester.pumpAndSettle();
        await tester.tap(_key('host-browser-install-confirm'));
        await tester.pump();
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(_key('host-browser-restart-needed'), findsOneWidget);
        expect(find.textContaining('interrupts running chats'), findsOneWidget);
        // The restart itself is never started from here.
        await tester.tap(_key('host-browser-open-host'));
        expect(opened, 1);
        expect(setup.installs, 1);

        // After the restart the same page shows the browser.
        host.current = _ready;
        await tester.tap(find.text('Try again'));
        await tester.pump();
        await tester.pump();
        await tester.pump();
        expect(_key('host-browser-frame'), findsOneWidget);
        await _close(tester);
      },
    );

    testWidgets('a refusal says why and leaves the button', (tester) async {
      final host = _FakeHost()..current = HostBrowserStatus.notInstalled;
      final setup = _FakeSetup()
        ..error = StateError('blocked by the security scan');
      await tester.pumpWidget(
        _app(NgHostBrowserPage(source: host, setup: setup)),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(_key('host-browser-install'));
      await tester.pumpAndSettle();
      await tester.tap(_key('host-browser-install-confirm'));
      await tester.pump();
      await tester.pump();
      expect(
        find.textContaining('The plugin was not installed.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('blocked by the security scan'),
        findsOneWidget,
      );
      expect(_key('host-browser-install'), findsOneWidget);
      expect(_key('host-browser-restart-needed'), findsNothing);
      await _close(tester);
    });

    test('the pinned commit is the plugin this build ships', () {
      // The server installs [hostBrowserPluginRef], not a branch. Whoever
      // changes the plugin must commit it, point the pin at that commit and
      // update this digest, so Ares never installs a plugin it was not
      // tested with.
      final root = Directory('hermes_plugins/ares_browser_view');
      final files =
          root
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => !f.path.contains('__pycache__'))
              .map((f) => f.path.replaceAll('\\', '/'))
              .toList()
            ..sort();
      final all = BytesBuilder();
      for (final path in files) {
        all.add(utf8.encode(path.substring(root.path.length + 1)));
        all.addByte(0);
        all.add(File(path).readAsBytesSync());
        all.addByte(0);
      }
      expect(
        sha256.convert(all.takeBytes()).toString(),
        '0bc14ac070a61c7a2638ec6928b596325fbdf007678afd7f06cd7717d46b35fe',
        reason: 'plugin changed: update hostBrowserPluginRef and this digest',
      );
      expect(hostBrowserPluginRef, matches(RegExp(r'^[0-9a-f]{40}$')));
      expect(
        hostBrowserPluginSource,
        endsWith('#hermes_plugins/ares_browser_view'),
      );
    });
  });

  test('every host-browser string exists in every language', () {
    Map<String, dynamic> arb(String locale) =>
        jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
            as Map<String, dynamic>;
    final english = arb('en');
    final keys = english.keys
        .where((k) => k.startsWith('ng_host_browser_'))
        .toList();
    expect(
      keys,
      containsAll([
        'ng_host_browser_trackpad',
        'ng_host_browser_trackpad_hint',
        'ng_host_browser_click',
      ]),
    );
    // Short, fixed words can legitimately read the same in a neighbouring
    // language; everything else must be translated.
    const maySame = {'ng_host_browser_control'};
    for (final locale in AppLocalizations.supportedLocales) {
      final tag = locale.countryCode == null && locale.scriptCode == null
          ? locale.languageCode
          : '${locale.languageCode}_${locale.scriptCode ?? locale.countryCode}';
      if (tag == 'en') continue;
      final strings = arb(tag);
      for (final key in keys) {
        final value = strings[key];
        expect(value, isA<String>(), reason: '$tag lacks $key');
        expect((value as String).trim(), isNotEmpty, reason: '$tag $key');
        if (!maySame.contains(key)) {
          expect(value, isNot(english[key]), reason: '$tag $key is English');
        }
        for (final placeholder in RegExp(
          r'\{(\w+)\}',
        ).allMatches(english[key] as String)) {
          expect(
            value,
            contains(placeholder.group(0)),
            reason: '$tag $key lost ${placeholder.group(0)}',
          );
        }
      }
    }
  });
}
