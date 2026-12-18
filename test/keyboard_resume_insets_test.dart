// Regression coverage for app-background / keyboard-resume stale composer gap:
// - Native pause/resume without keyboard-hide metric reanchors composer cleanly
// - Simulated hide metrics delivered while backgrounded OR delayed after resume
// - Focus release on real background (hidden/paused), not transient inactive
// - Preserved draft text + TextSelection, no auto-send, no transcript jump
// - Retained-visible keyboard stays above keyboard with zero overlap
// - Reopen/dismiss keyboard after resume reanchor
// - Rapid background/resume loops, chat switch in background, route disposal
// - Portrait/landscape, textScale 2.0, iOS home indicator & Android gesture/3-btn
// - Per-FlutterView DPR isolation (no global firstView leakage)
// - Optional artifact PNG capture via --dart-define=CAPTURE_ARTIFACTS=true
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/utils/above_composer.dart';
import 'package:hermes_android/core/widgets/keyboard_room.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/main_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/transcript_follow.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _fieldKey = ValueKey('ng-composer-field');
const _sendTooltip = 'Send';
const _attachTooltip = 'Attach';
const _micTooltip = 'Dictate';
const _viewportChannelName = 'com.hermesagent.ares/viewport';
const _captureArtifacts = bool.fromEnvironment('CAPTURE_ARTIFACTS');

SavedConnection _connection({String id = 'kb-resume'}) => SavedConnection(
  id: id,
  label: 'Home',
  host: '10.0.0.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://10.0.0.5:9119',
  singleLogin: true,
  signInMethod: 'none',
  dashboardProxied: true,
  gatewayProfile: 'work',
);

class _FakeGateway extends NextGenGateway {
  _FakeGateway({
    required DashboardClient dashboard,
    SavedConnection? connection,
  }) : super(connection ?? _connection(), dashboard: dashboard);

  final WsClient _socket = WsClient('http://10.0.0.5:9119');
  final List<String> calls = <String>[];
  final List<Map<String, dynamic>> sentParams = <Map<String, dynamic>>[];

  @override
  WsClient? get socket => _socket;

  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => _socket;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add(method);
    if (method == 'chat.send' || method == 'session.send') {
      sentParams.add(params);
    }
    if (method == 'commands.catalog') return {'pairs': const <Object>[]};
    if (method == 'sessions.list') return {'sessions': const <Object>[]};
    if (method == 'session.history') return {'messages': const <Object>[]};
    return const {};
  }
}

DashboardClient _mockDashboard({List<String>? httpRequests}) => DashboardClient(
  host: '10.0.0.5',
  proxied: true,
  httpClient: MockClient((req) async {
    httpRequests?.add('${req.method} ${req.url.path}');
    if (req.url.path.contains('/api/sessions') &&
        !req.url.path.contains('/messages')) {
      return http.Response(
        jsonEncode({'sessions': const <Object>[]}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response(
      jsonEncode({'messages': const <Object>[]}),
      200,
      headers: {'content-type': 'application/json'},
    );
  }),
);

void _configureView(
  WidgetTester tester, {
  required Size logicalSize,
  double dpr = 3.0,
  double topPadding = 59.0,
  double bottomPadding = 34.0,
  double gestureLeft = 0.0,
  double textScale = 1.0,
}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = Size(
    logicalSize.width * dpr,
    logicalSize.height * dpr,
  );
  tester.view.viewPadding = FakeViewPadding(
    top: topPadding * dpr,
    bottom: bottomPadding * dpr,
  );
  tester.view.padding = FakeViewPadding(
    top: topPadding * dpr,
    bottom: bottomPadding * dpr,
  );
  tester.view.systemGestureInsets = FakeViewPadding(left: gestureLeft * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
}

void _setKeyboardInset(
  WidgetTester tester,
  double logicalBottom, {
  double bottomPadding = 34.0,
  double topPadding = 59.0,
}) {
  final dpr = tester.view.devicePixelRatio;
  tester.view.viewInsets = FakeViewPadding(bottom: logicalBottom * dpr);
  // Mirror Flutter engine ViewPadding -> Padding derivation:
  // padding.bottom = max(0, viewPadding.bottom - viewInsets.bottom).
  final effectiveBottomPadding = (bottomPadding - logicalBottom).clamp(
    0.0,
    double.infinity,
  );
  tester.view.padding = FakeViewPadding(
    top: topPadding * dpr,
    bottom: effectiveBottomPadding * dpr,
  );
}

Future<void> _pumpFrames(WidgetTester tester, [int count = 4]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> _background(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await tester.pump();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  await tester.pump();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await _pumpFrames(tester, 2);
}

Future<void> _resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  await tester.pump();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await tester.pump();
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await _pumpFrames(tester, 4);
}

Rect _composerChromeRect(WidgetTester tester) {
  final fieldRect = tester.getRect(find.byKey(_fieldKey));
  final sendRect = tester.getRect(find.byTooltip(_sendTooltip));
  return fieldRect.expandToInclude(sendRect);
}

void _expectComposerInBottomSafeArea(
  WidgetTester tester, {
  required double viewportHeight,
  required double bottomSafeArea,
  required String reason,
}) {
  final chrome = _composerChromeRect(tester);
  final safeBottom = viewportHeight - bottomSafeArea;
  // Composer sits inside SafeArea(top:false) + Padding(bottom: 10) +
  // container bottom padding (6) -> send icon bottom is ~16..24 px above safeBottom.
  expect(
    chrome.bottom,
    lessThanOrEqualTo(safeBottom + 0.5),
    reason: '$reason: composer overlaps bottom safe area ($chrome vs $safeBottom)',
  );
  expect(
    safeBottom - chrome.bottom,
    lessThanOrEqualTo(48.0),
    reason:
        '$reason: stale gap below composer! chrome=$chrome safeBottom=$safeBottom',
  );
  expect(find.byKey(_fieldKey).hitTestable(), findsOneWidget);
  expect(find.byTooltip(_sendTooltip).hitTestable(), findsOneWidget);
  expect(find.byTooltip(_attachTooltip).hitTestable(), findsOneWidget);
}

void _expectComposerAboveKeyboard(
  WidgetTester tester, {
  required double viewportHeight,
  required double keyboardHeight,
  required String reason,
}) {
  final kbTop = viewportHeight - keyboardHeight;
  final chrome = _composerChromeRect(tester);
  expect(chrome.top, greaterThanOrEqualTo(0), reason: '$reason: clipped top');
  expect(
    chrome.bottom,
    lessThanOrEqualTo(kbTop + 0.5),
    reason: '$reason: composer overlaps keyboard ($chrome vs kbTop=$kbTop)',
  );
  expect(find.byKey(_fieldKey).hitTestable(), findsOneWidget);
  expect(find.byTooltip(_sendTooltip).hitTestable(), findsOneWidget);
  expect(find.byTooltip(_attachTooltip).hitTestable(), findsOneWidget);
  expect(find.byTooltip(_micTooltip).hitTestable(), findsOneWidget);
}

void main() {
  final textInputCalls = <MethodCall>[];
  Map<String, dynamic>? mockViewportResult;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    textInputCalls.clear();
    mockViewportResult = null;
    NextGenLook.instance
      ..themeMode = ThemeMode.dark
      ..accent = NgAccent.blue
      ..pureBlack = false
      ..glow = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.textInput, (call) async {
          textInputCalls.add(call);
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(_viewportChannelName), (
          call,
        ) async {
          if (call.method == 'getKeyboardInset') {
            return mockViewportResult;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.textInput, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(_viewportChannelName),
          null,
        );
  });

  Future<({NgChatController chat, _FakeGateway gateway, List<String> httpReqs})>
  pumpRealMainChat(
    WidgetTester tester, {
    TargetPlatform? platform,
    Size logicalSize = const Size(390, 844),
    double dpr = 3.0,
    double topPadding = 59.0,
    double bottomPadding = 34.0,
    double gestureLeft = 0.0,
    double textScale = 1.0,
    List<NgItem>? items,
    GlobalKey? repaintKey,
  }) async {
    if (platform != null) {
      debugDefaultTargetPlatformOverride = platform;
    }
    _configureView(
      tester,
      logicalSize: logicalSize,
      dpr: dpr,
      topPadding: topPadding,
      bottomPadding: bottomPadding,
      gestureLeft: gestureLeft,
      textScale: textScale,
    );
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    final httpReqs = <String>[];
    final gateway = _FakeGateway(dashboard: _mockDashboard(httpRequests: httpReqs));
    final prefs = await SharedPreferences.getInstance();
    final connManager = ConnectionManager(prefs);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      gateway.dispose();
    });

    Widget app = MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      home: NgScope(
        connManager: connManager,
        gateway: gateway,
        connections: [gateway.connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: const NgMainPage(coldStart: false),
      ),
    );
    if (repaintKey != null) {
      app = RepaintBoundary(key: repaintKey, child: app);
    }

    await tester.pumpWidget(app);
    await _pumpFrames(tester, 6);
    final chat = tester.widget<NgChatView>(find.byType(NgChatView)).chat;
    if (items != null) {
      chat.items
        ..clear()
        ..addAll(items);
      chat.notifyListeners();
      await _pumpFrames(tester, 4);
    }
    return (chat: chat, gateway: gateway, httpReqs: httpReqs);
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '${platform.name}: pause/resume without hide metric reanchors composer, '
      'releases focus, and preserves draft text + selection',
      (tester) async {
        final h = await pumpRealMainChat(
          tester,
          bottomPadding: platform == TargetPlatform.iOS ? 34.0 : 48.0,
        );
        final bottomSafe = platform == TargetPlatform.iOS ? 34.0 : 48.0;

        // Open keyboard, focus composer, type draft with non-collapsed selection.
        await tester.tap(find.byKey(_fieldKey));
        _setKeyboardInset(tester, 340.0, bottomPadding: bottomSafe);
        await _pumpFrames(tester, 4);

        final fieldWidget = tester.widget<TextField>(find.byKey(_fieldKey));
        final controller = fieldWidget.controller!;
        final focusNode = fieldWidget.focusNode!;
        await tester.enterText(find.byKey(_fieldKey), 'Check resume gap');
        controller.selection = const TextSelection(
          baseOffset: 6,
          extentOffset: 12,
        );
        await _pumpFrames(tester, 2);

        expect(focusNode.hasFocus, isTrue);
        _expectComposerAboveKeyboard(
          tester,
          viewportHeight: 844.0,
          keyboardHeight: 340.0,
          reason: '${platform.name} before background',
        );

        final callsBefore = h.gateway.calls.length;
        final httpBefore = h.httpReqs.length;
        textInputCalls.clear();

        // Background and return WITHOUT any keyboard-hide metric arriving!
        await _background(tester);
        await _resume(tester);

        expect(tester.takeException(), isNull);
        expect(
          focusNode.hasFocus,
          isFalse,
          reason: '${platform.name}: focus should not remain stuck without IME',
        );
        _expectComposerInBottomSafeArea(
          tester,
          viewportHeight: 844.0,
          bottomSafeArea: bottomSafe,
          reason: '${platform.name} resumed without hide metric',
        );
        expect(controller.text, 'Check resume gap');
        expect(
          controller.selection,
          const TextSelection(baseOffset: 6, extentOffset: 12),
        );
        expect(h.gateway.sentParams, isEmpty);
        // Rebuilding/resuming should not trigger eager dashboard/model fetches.
        expect(
          h.gateway.calls.skip(callsBefore).where((m) => m.contains('model')),
          isEmpty,
        );
        expect(
          h.httpReqs.skip(httpBefore).where((r) => r.contains('model')),
          isEmpty,
        );

        // Now tap composer again to reopen keyboard -> composer lifts above keyboard.
        await tester.tap(find.byKey(_fieldKey));
        _setKeyboardInset(tester, 340.0, bottomPadding: bottomSafe);
        await _pumpFrames(tester, 4);
        expect(focusNode.hasFocus, isTrue);
        _expectComposerAboveKeyboard(
          tester,
          viewportHeight: 844.0,
          keyboardHeight: 340.0,
          reason: '${platform.name} reopened keyboard',
        );

        // Dismiss keyboard -> returns to bottom safe area cleanly.
        focusNode.unfocus();
        _setKeyboardInset(tester, 0.0, bottomPadding: bottomSafe);
        await _pumpFrames(tester, 4);
        _expectComposerInBottomSafeArea(
          tester,
          viewportHeight: 844.0,
          bottomSafeArea: bottomSafe,
          reason: '${platform.name} dismissed keyboard',
        );
        expect(controller.text, 'Check resume gap');
        expect(h.chat.items, isEmpty);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'hide metrics delivered while backgrounded OR delayed until after resumed '
    'reanchor composer and release focus cleanly',
    (tester) async {
      await pumpRealMainChat(tester);

      // Subcase A: hide metric delivered while backgrounded.
      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      final field = tester.widget<TextField>(find.byKey(_fieldKey));
      await tester.enterText(find.byKey(_fieldKey), 'Draft alpha');
      field.controller!.selection = const TextSelection.collapsed(offset: 5);
      await _pumpFrames(tester, 2);

      await _background(tester);
      _setKeyboardInset(tester, 0.0);
      await _pumpFrames(tester, 2);
      await _resume(tester);

      expect(field.focusNode!.hasFocus, isFalse);
      _expectComposerInBottomSafeArea(
        tester,
        viewportHeight: 844.0,
        bottomSafeArea: 34.0,
        reason: 'hide delivered in background',
      );
      expect(field.controller!.text, 'Draft alpha');
      expect(
        field.controller!.selection,
        const TextSelection.collapsed(offset: 5),
      );

      // Subcase B: hide metric delayed until after resumed.
      await tester.showKeyboard(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      expect(field.focusNode!.hasFocus, isTrue);

      await _background(tester);
      await _resume(tester);
      // Delayed hide arrives after resume.
      _setKeyboardInset(tester, 0.0);
      await _pumpFrames(tester, 4);

      expect(field.focusNode!.hasFocus, isFalse);
      _expectComposerInBottomSafeArea(
        tester,
        viewportHeight: 844.0,
        bottomSafeArea: 34.0,
        reason: 'delayed hide after resume',
      );
      expect(field.controller!.text, 'Draft alpha');
      expect(
        field.controller!.selection,
        const TextSelection.collapsed(offset: 5),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'transient inactive without background keeps focus, keyboard inset, and selection',
    (tester) async {
      await pumpRealMainChat(tester);
      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      final field = tester.widget<TextField>(find.byKey(_fieldKey));
      await tester.enterText(find.byKey(_fieldKey), 'Notification shade');
      field.controller!.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 12,
      );
      await _pumpFrames(tester, 2);

      textInputCalls.clear();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await _pumpFrames(tester, 2);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _pumpFrames(tester, 3);

      expect(field.focusNode!.hasFocus, isTrue);
      expect(
        textInputCalls.where((c) => c.method == 'TextInput.clearClient'),
        isEmpty,
      );
      _expectComposerAboveKeyboard(
        tester,
        viewportHeight: 844.0,
        keyboardHeight: 340.0,
        reason: 'transient inactive',
      );
      expect(field.controller!.text, 'Notification shade');
      expect(
        field.controller!.selection,
        const TextSelection(baseOffset: 0, extentOffset: 12),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'retained-visible keyboard on resume stays above keyboard without overlap',
    (tester) async {
      mockViewportResult = {'visible': true, 'bottomInset': 340.0};
      await pumpRealMainChat(tester);
      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      await tester.enterText(find.byKey(_fieldKey), 'Kept visible');
      await _pumpFrames(tester, 2);

      await _background(tester);
      await _resume(tester);

      _expectComposerAboveKeyboard(
        tester,
        viewportHeight: 844.0,
        keyboardHeight: 340.0,
        reason: 'platform retained keyboard',
      );
      expect(
        tester.widget<TextField>(find.byKey(_fieldKey)).controller!.text,
        'Kept visible',
      );

      // Post-resume resize metric also respected.
      _setKeyboardInset(tester, 290.0);
      await _pumpFrames(tester, 3);
      _expectComposerAboveKeyboard(
        tester,
        viewportHeight: 844.0,
        keyboardHeight: 290.0,
        reason: 'post-resume keyboard resize',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'multiple rapid background/resume loops remain stable with no repeated TextInput churn',
    (tester) async {
      final h = await pumpRealMainChat(tester);
      final field = tester.widget<TextField>(find.byKey(_fieldKey));

      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 320.0, bottomPadding: 48.0);
      await _pumpFrames(tester, 3);
      await tester.enterText(find.byKey(_fieldKey), 'Loop draft');
      field.controller!.selection = const TextSelection(
        baseOffset: 2,
        extentOffset: 7,
      );
      await _pumpFrames(tester, 2);

      for (var i = 0; i < 4; i++) {
        textInputCalls.clear();
        await _background(tester);
        // Unfocus happens once on background, not repeatedly.
        expect(
          textInputCalls
              .where((c) => c.method == 'TextInput.clearClient')
              .length,
          lessThanOrEqualTo(1),
        );
        await _resume(tester);
        _expectComposerInBottomSafeArea(
          tester,
          viewportHeight: 844.0,
          bottomSafeArea: 48.0,
          reason: 'rapid loop $i',
        );
        if (i.isEven) {
          _setKeyboardInset(tester, 0.0, bottomPadding: 48.0);
          await _pumpFrames(tester, 2);
          await tester.showKeyboard(find.byKey(_fieldKey));
          _setKeyboardInset(tester, 320.0, bottomPadding: 48.0);
          await _pumpFrames(tester, 3);
        }
      }

      _setKeyboardInset(tester, 0.0, bottomPadding: 48.0);
      await _pumpFrames(tester, 3);
      expect(tester.takeException(), isNull);
      expect(field.controller!.text, 'Loop draft');
      expect(
        field.controller!.selection,
        const TextSelection(baseOffset: 2, extentOffset: 7),
      );
      expect(h.gateway.sentParams, isEmpty);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'switching chat during background and route disposal produce zero errors or stale gap',
    (tester) async {
      await pumpRealMainChat(tester);
      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      await tester.enterText(find.byKey(_fieldKey), 'Chat A draft');
      await _pumpFrames(tester, 2);

      await _background(tester);

      // Switch chat while backgrounded.
      await tester.tap(find.byTooltip('New chat'));
      await _pumpFrames(tester, 3);
      await _resume(tester);

      expect(tester.takeException(), isNull);
      _expectComposerInBottomSafeArea(
        tester,
        viewportHeight: 844.0,
        bottomSafeArea: 34.0,
        reason: 'switched chat during background',
      );

      // Pushed NgChatView route disposal across background/resume.
      final routeChat = NgChatController(
        _FakeGateway(dashboard: _mockDashboard()),
        sessionId: 'pushed-1',
      );
      addTearDown(routeChat.dispose);
      final nav = Navigator.of(tester.element(find.byType(NgMainPage)));
      unawaited(
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => NgScope(
              connManager: NgScope.of(
                tester.element(find.byType(NgMainPage)),
              ).connManager,
              gateway: routeChat.gateway,
              connections: [routeChat.gateway.connection],
              switchTo: (_) async {},
              addGateway: () async {},
              signOut: (_) async {},
              reload: () async {},
              signInAgain: () async {},
              child: NgChatView(chat: routeChat),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_fieldKey).last);
      _setKeyboardInset(tester, 300.0);
      await _pumpFrames(tester, 3);
      await _background(tester);
      nav.pop();
      await _resume(tester);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'preserves transcript scroll position on resume without forced tail jump',
    (tester) async {
      final items = <NgItem>[
        for (var i = 0; i < 30; i++)
          NgUserItem('u$i', 'Message $i\nLine 2\nLine 3'),
      ];
      await pumpRealMainChat(tester, items: items);

      final scrollFinder = find.descendant(
        of: find.byType(NgTranscriptListView),
        matching: find.byType(Scrollable),
      );
      final scroll = tester.state<ScrollableState>(scrollFinder.first).position;
      scroll.jumpTo(260.0);
      await _pumpFrames(tester, 2);
      final beforeOffset = scroll.pixels;
      expect(beforeOffset, greaterThan(200.0));

      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      await _background(tester);
      await _resume(tester);

      expect(scroll.pixels, closeTo(beforeOffset, 1.0));
      _expectComposerInBottomSafeArea(
        tester,
        viewportHeight: 844.0,
        bottomSafeArea: 34.0,
        reason: 'scrolled transcript resume',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'portrait/landscape, textScale 2.0, gesture and 3-button nav stay aligned without overlap',
    (tester) async {
      final configs = [
        (
          name: 'portrait-ios-home-x2',
          platform: TargetPlatform.iOS,
          size: const Size(390, 844),
          dpr: 3.0,
          top: 59.0,
          bottom: 34.0,
          gestureLeft: 0.0,
          scale: 2.0,
          kb: 340.0,
        ),
        (
          name: 'landscape-ios-x2',
          platform: TargetPlatform.iOS,
          size: const Size(844, 390),
          dpr: 3.0,
          top: 0.0,
          bottom: 21.0,
          gestureLeft: 0.0,
          scale: 2.0,
          kb: 200.0,
        ),
        (
          name: 'android-3button-x2',
          platform: TargetPlatform.android,
          size: const Size(390, 844),
          dpr: 2.0,
          top: 24.0,
          bottom: 48.0,
          gestureLeft: 0.0,
          scale: 2.0,
          kb: 320.0,
        ),
        (
          name: 'android-gesture-x2',
          platform: TargetPlatform.android,
          size: const Size(390, 844),
          dpr: 2.0,
          top: 24.0,
          bottom: 24.0,
          gestureLeft: 20.0,
          scale: 2.0,
          kb: 320.0,
        ),
      ];

      try {
        for (final cfg in configs) {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          tester.view.reset();
          await pumpRealMainChat(
            tester,
            platform: cfg.platform,
            logicalSize: cfg.size,
            dpr: cfg.dpr,
            topPadding: cfg.top,
            bottomPadding: cfg.bottom,
            gestureLeft: cfg.gestureLeft,
            textScale: cfg.scale,
          );
          await tester.tap(find.byKey(_fieldKey));
          _setKeyboardInset(
            tester,
            cfg.kb,
            bottomPadding: cfg.bottom,
            topPadding: cfg.top,
          );
          await _pumpFrames(tester, 3);
          _expectComposerAboveKeyboard(
            tester,
            viewportHeight: cfg.size.height,
            keyboardHeight: cfg.kb,
            reason: '${cfg.name} open',
          );

          await _background(tester);
          await _resume(tester);
          expect(tester.takeException(), isNull, reason: cfg.name);
          _expectComposerInBottomSafeArea(
            tester,
            viewportHeight: cfg.size.height,
            bottomSafeArea: cfg.bottom,
            reason: '${cfg.name} resumed',
          );
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'desktop multi-window / hardware keyboard resume leaves layout and viewInsets unaffected',
    (tester) async {
      await pumpRealMainChat(
        tester,
        logicalSize: const Size(1024, 720),
        dpr: 2.0,
        topPadding: 0.0,
        bottomPadding: 0.0,
      );
      await tester.tap(find.byKey(_fieldKey));
      await _pumpFrames(tester, 2);
      final field = tester.widget<TextField>(find.byKey(_fieldKey));
      await tester.enterText(find.byKey(_fieldKey), 'Desktop draft');
      await _pumpFrames(tester, 2);

      await _background(tester);
      await _resume(tester);

      expect(tester.takeException(), isNull);
      _expectComposerInBottomSafeArea(
        tester,
        viewportHeight: 720.0,
        bottomSafeArea: 0.0,
        reason: 'desktop resume',
      );
      expect(field.controller!.text, 'Desktop draft');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'shared keyboard helpers respect per-FlutterView DPR rather than global firstView',
    (tester) async {
      tester.view.devicePixelRatio = 3.0;
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.viewInsets = const FakeViewPadding(bottom: 1020);
      addTearDown(tester.view.reset);

      final secondaryView = _SecondaryFlutterView(
        base: tester.view,
        viewId: 42,
        devicePixelRatio: 2.0,
        physicalSize: const Size(800, 1200),
        viewInsets: const FakeViewPadding(bottom: 400),
      );

      late double readKb;
      late double readCap;

      await tester.pumpWidget(
        wrapWithView: false,
        View(
          view: secondaryView,
          child: MediaQuery.fromView(
            view: secondaryView,
            child: Builder(
              builder: (context) {
                readKb = keyboardHeightOf(context);
                readCap = aboveComposerMaxHeight(
                  context,
                  fraction: 0.4,
                  withKeyboard: 0.2,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // Secondary view has 400 physical px at DPR 2.0 -> 200.0 logical (NOT firstView's 340.0).
      expect(readKb, closeTo(200.0, 0.01));
      expect(readCap, closeTo((600.0 - 200.0) * 0.2, 0.01));
    },
  );

  testWidgets(
    'active _InputPanel clarify field releases focus on background, keeps answer text, '
    'and reanchors without stale gap on resume',
    (tester) async {
      final h = await pumpRealMainChat(tester);
      h.chat.request = NgInputRequest.parse(
        NgServerRequest(
          GatewayServerRequest.synthetic(
            id: 'req-clarify',
            method: 'clarify',
            params: {
              'question': 'Which target environment?',
              'session_id': h.chat.storedId ?? 'rt',
            },
            respond: (_) => true,
          ),
        ),
      );
      h.chat.notifyListeners();
      await _pumpFrames(tester, 4);

      final answerField = find.byType(TextField);
      expect(answerField, findsOneWidget);
      await tester.tap(answerField);
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      await tester.enterText(answerField, 'staging-west');
      final fieldWidget = tester.widget<TextField>(answerField);
      fieldWidget.controller!.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 7,
      );
      await _pumpFrames(tester, 2);

      await _background(tester);
      await _resume(tester);

      expect(tester.takeException(), isNull);
      expect(fieldWidget.focusNode?.hasFocus ?? false, isFalse);
      expect(fieldWidget.controller!.text, 'staging-west');
      expect(
        fieldWidget.controller!.selection,
        const TextSelection(baseOffset: 0, extentOffset: 7),
      );
      final panelRect = tester.getRect(answerField);
      expect(panelRect.bottom, lessThanOrEqualTo(844.0 - 34.0 + 0.5));
      expect(844.0 - 34.0 - panelRect.bottom, lessThanOrEqualTo(100.0));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  if (_captureArtifacts) {
    testWidgets('capture keyboard-resume widget artifact', (tester) async {
      final repaintKey = GlobalKey();
      final items = <NgItem>[
        NgUserItem('u1', 'Summarize the latest logs please.'),
        NgAssistantItem('a1')
          ..text = 'All checks completed cleanly across 3 nodes.',
      ];
      await pumpRealMainChat(
        tester,
        logicalSize: const Size(390, 844),
        dpr: 2.0,
        topPadding: 59.0,
        bottomPadding: 34.0,
        items: items,
        repaintKey: repaintKey,
      );
      await tester.tap(find.byKey(_fieldKey));
      _setKeyboardInset(tester, 340.0);
      await _pumpFrames(tester, 3);
      await tester.enterText(find.byKey(_fieldKey), 'Draft before swipe home');
      await _pumpFrames(tester, 2);

      await _background(tester);
      await _resume(tester);
      await _pumpFrames(tester, 4);

      final boundary =
          repaintKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final outPath =
          Platform.environment['ARTIFACT_OUT'] ??
          'artifacts/keyboard-resume/capture.png';
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File(outPath);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
      });
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}

class _SecondaryFlutterView extends Fake implements ui.FlutterView {
  _SecondaryFlutterView({
    required this.base,
    required this.viewId,
    required this.devicePixelRatio,
    required this.physicalSize,
    required this.viewInsets,
  });

  final ui.FlutterView base;

  @override
  final int viewId;

  @override
  final double devicePixelRatio;

  @override
  final Size physicalSize;

  @override
  ui.ViewConstraints get physicalConstraints =>
      ui.ViewConstraints.tight(physicalSize);

  @override
  final ui.ViewPadding viewInsets;

  @override
  ui.ViewPadding get padding => ui.ViewPadding.zero;

  @override
  ui.ViewPadding get viewPadding => ui.ViewPadding.zero;

  @override
  ui.ViewPadding get systemGestureInsets => ui.ViewPadding.zero;

  @override
  List<ui.DisplayFeature> get displayFeatures => const [];

  @override
  ui.DisplayCornerRadii? get displayCornerRadii => base.displayCornerRadii;

  @override
  ui.GestureSettings get gestureSettings => base.gestureSettings;

  @override
  ui.Display get display => base.display;

  @override
  ui.PlatformDispatcher get platformDispatcher => base.platformDispatcher;

  @override
  void render(ui.Scene scene, {Size? size}) {}

  @override
  void updateSemantics(ui.SemanticsUpdate update) {}
}
