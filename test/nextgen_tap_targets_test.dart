// #541: icon-only controls keep >= 48 dp hit areas at 1.0x and 1.3x text,
// without changing the visible icon size unless "Scale icons with text size"
// is on.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/dashboard_api_client.dart';
import 'package:hermes_android/core/settings/settings_browser.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/icon_scale.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_chat_updates.dart';
import 'support/settings_fixture.dart';

final double _now = DateTime.now().millisecondsSinceEpoch / 1000.0;

SavedConnection _conn() => SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

Session _row(String id, String title) => Session(
  id: id,
  title: title,
  model: 'm',
  source: 'desktop',
  messageCount: 2,
  isActive: false,
  preview: '',
  startedAt: 1000,
  lastActive: _now - 300,
);

class _Api extends DashboardApiClient {
  _Api(super.dashboard) : super.withDashboard();

  @override
  Future<bool?> showSubagentSessions({String? profile}) async => false;

  @override
  Future<SessionListPage> getSessionsPage({
    int limit = 50,
    int offset = 0,
    String? title,
    String? excludeSources,
    bool Function()? maySendSearch,
    Duration timeout = ApiClient.requestTimeout,
  }) async => SessionListPage(
    sessions: offset == 0 ? [_row('open', 'On screen')] : const [],
    hasMore: false,
  );
}

Widget _app(
  SharedPreferences prefs,
  NextGenGateway gateway,
  double scale,
  Widget child,
) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  builder: (context, inner) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: NgIconScaleScope(child: inner!),
  ),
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

Future<void> _pumpChat(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final prefs = await SharedPreferences.getInstance();
  final gateway = NextGenGateway(_conn());
  final chat = NgChatController(gateway, sessionId: 'stored')
    ..runtimeId = 'stored';
  chat.debugApplyHistory([
    {'role': 'user', 'content': 'Q'},
    {'role': 'assistant', 'content': 'An answer'},
  ]);
  addTearDown(() {
    chat.dispose();
    gateway.dispose();
  });
  await tester.pumpWidget(
    _app(
      prefs,
      gateway,
      scale,
      NgChatView(chat: chat, onOpenSidebar: () {}, onNewChat: () {}),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpSidebar(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final prefs = await SharedPreferences.getInstance();
  final gateway = NextGenGateway(_conn());
  gateway.api = _Api(gateway.dashboard);
  NgScope scope(Widget child) => NgScope(
    connManager: ConnectionManager(prefs),
    gateway: gateway,
    connections: [gateway.connection],
    switchTo: (_) async {},
    addGateway: () async {},
    signOut: (_) async {},
    reload: () async {},
    signInAgain: () async {},
    child: child,
  );
  final model = NgSessionsModel(scope(const SizedBox()))
    ..sessions = [_row('open', 'On screen'), _row('a', 'Alpha')]
    ..currentId = 'open';
  addTearDown(() {
    model.dispose();
    gateway.dispose();
  });
  await tester.pumpWidget(
    _app(
      prefs,
      gateway,
      scale,
      NgSessionsSidebar(
        model: model,
        currentSessionId: 'open',
        onOpen: (_) {},
        onNewChat: () {},
        onDestination: (_) {},
      ),
    ),
  );
  await tester.pump();
}

Finder _copy() => find.widgetWithIcon(IconButton, Icons.copy_rounded);

double _iconSize(WidgetTester tester, Finder button, IconData icon) => tester
    .getSize(find.descendant(of: button, matching: find.byIcon(icon)))
    .height;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenScaleIconsWithText.value = false;
    mockChatImageRecovery();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });
  tearDown(() {
    nextGenScaleIconsWithText.value = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('per-message Copy is a >= 48 dp target at ${scale}x', (
      tester,
    ) async {
      await _pumpChat(tester, scale);
      final size = tester.getSize(_copy());
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      // Default: the glyph keeps its 17 dp design size.
      expect(_iconSize(tester, _copy(), Icons.copy_rounded), 17);
      expect(find.byTooltip('Copy'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('session rows and their ⋯ button are >= 48 dp at ${scale}x', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await _pumpSidebar(tester, scale);
        for (final id in ['open', 'a']) {
          final row = tester.getSize(find.byKey(ValueKey('ng-session-$id')));
          expect(row.height, greaterThanOrEqualTo(48), reason: id);
        }
        // The open chat shows ⋯ on desktop; it was a 28 dp shrink-wrapped box.
        final more = find.byKey(const ValueKey('ng-session-more-open'));
        expect(more, findsOneWidget);
        final size = tester.getSize(more);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(_iconSize(tester, more, Icons.more_horiz), 18);
        expect(tester.widget<IconButton>(more).tooltip, isNotEmpty);
        await tester.pumpWidget(const SizedBox());
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  group('Scale icons with text size', () {
    test('defaults off and maps the text scale through one clamp', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(NgIconScale.read(prefs), isFalse);
      double f(double s, bool on) =>
          NgIconScale.factorFor(TextScaler.linear(s), enabled: on);
      expect(f(2.0, false), 1.0);
      expect(f(0.8, true), 1.0);
      expect(f(1.15, true), closeTo(1.15, 1e-9));
      expect(f(2.0, true), 1.3);
    });

    test('persists and is loaded on restart', () async {
      final prefs = await SharedPreferences.getInstance();
      expect(await NgIconScale.set(prefs, true), isTrue);
      expect(prefs.getBool(NgIconScale.prefKey), isTrue);
      nextGenScaleIconsWithText.value = false;
      NextGenPreferences.load(prefs);
      expect(nextGenScaleIconsWithText.value, isTrue);
      await NgIconScale.set(prefs, false);
      NextGenPreferences.load(prefs);
      expect(nextGenScaleIconsWithText.value, isFalse);
    });

    testWidgets('on grows icons with text; off restores them live', (
      tester,
    ) async {
      await _pumpChat(tester, 1.3);
      expect(_iconSize(tester, _copy(), Icons.copy_rounded), 17);
      final newChat = find.widgetWithIcon(IconButton, Icons.edit_square);
      expect(newChat, findsOneWidget);
      // App bar actions are sized by AppBar's own icon theme (24 dp).
      expect(_iconSize(tester, newChat, Icons.edit_square), 24);

      nextGenScaleIconsWithText.value = true;
      await tester.pump();
      // Button styles animate their icon size; let it finish.
      await tester.pump(const Duration(seconds: 1));
      expect(
        _iconSize(tester, _copy(), Icons.copy_rounded),
        closeTo(17 * 1.3, 0.01),
      );
      expect(
        _iconSize(tester, newChat, Icons.edit_square),
        closeTo(24 * 1.3, 0.01),
      );
      expect(tester.getSize(_copy()).height, greaterThanOrEqualTo(48));

      nextGenScaleIconsWithText.value = false;
      await tester.pump();
      // Button styles animate their icon size; let it finish.
      await tester.pump(const Duration(seconds: 1));
      expect(_iconSize(tester, _copy(), Icons.copy_rounded), 17);
      expect(_iconSize(tester, newChat, Icons.edit_square), 24);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('on at 1.0x text leaves icons unchanged', (tester) async {
      nextGenScaleIconsWithText.value = true;
      await _pumpChat(tester, 1.0);
      expect(_iconSize(tester, _copy(), Icons.copy_rounded), 17);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'Settings > Appearance switch: default off, toggles, persists',
      (tester) async {
        SettingsFixture.platforms();
        final prefs = await SharedPreferences.getInstance();
        final fixture = SettingsFixture(prefs);
        addTearDown(fixture.dispose);
        await tester.pumpWidget(
          fixture.app(category: SettingsCategory.appearance),
        );
        await tester.pumpAndSettle();
        final toggle = find.byKey(const ValueKey('ng-scale-icons-with-text'));
        await tester.scrollUntilVisible(
          toggle,
          150,
          scrollable: find
              .descendant(
                of: find.byKey(const ValueKey('settings-list-appearance')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Scale icons with text size'), findsOneWidget);
        expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(nextGenScaleIconsWithText.value, isTrue);
        expect(prefs.getBool(NgIconScale.prefKey), isTrue);
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(nextGenScaleIconsWithText.value, isFalse);
        expect(prefs.getBool(NgIconScale.prefKey), isFalse);
      },
    );

    testWidgets('Settings search finds the switch', (tester) async {
      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      await tester.pumpWidget(fixture.app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('settings-search')),
        'Scale icons',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-result-ng.scaleIcons')),
        findsOneWidget,
      );
    });

    testWidgets('320 px at 2.0x text: settings cards and switches fit', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SettingsFixture.platforms();
      final prefs = await SharedPreferences.getInstance();
      final fixture = SettingsFixture(prefs);
      addTearDown(fixture.dispose);
      for (final (category, key) in [
        (SettingsCategory.appearance, 'ng-scale-icons-with-text'),
        (SettingsCategory.chat, 'ng-toolbar-customisable'),
        (SettingsCategory.chat, 'ng-toolbar-show-title'),
      ]) {
        await tester.pumpWidget(fixture.app(category: category, scale: 2.0));
        await tester.pumpAndSettle();
        final toggle = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          toggle,
          150,
          scrollable: find
              .descendant(
                of: find.byKey(ValueKey('settings-list-${category.name}')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull, reason: key);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
