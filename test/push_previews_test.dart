import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connector_push.dart';
import 'package:hermes_android/core/services/mobile_push_api.dart';
import 'package:hermes_android/core/services/mobile_push_service.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/push_previews_settings.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'mobile_push_service_test.dart' as fixture;

/// Connector pairing without a native channel; records visible cancellation.
class _Connector extends ConnectorPush {
  _Connector({bool paired = false}) : super.forTest() {
    state.value = ConnectorPushState(
      paired: paired,
      connectionId: paired ? 'conn-1' : null,
    );
  }
  int cancels = 0;
  @override
  Future<ConnectorPushState> refresh() async => state.value;
  @override
  Future<void> cancelVisible() async => cancels++;
}

Map<String, dynamic> _caps({bool previews = true}) => {
  'schema': 1,
  'registration_fence': 1,
  'session_scope_modes': ['explicit', 'authorized'],
  'enabled': true,
  'transports': ['webpush'],
  if (previews)
    'previews': {
      'schema': 1,
      'max_chars': 240,
      'kinds': ['turn_done'],
    },
  'vapid_public_key': base64Url
      .encode([4, ...List<int>.filled(64, 1)])
      .replaceAll('=', ''),
};

Future<void> _pump(
  WidgetTester tester,
  _Connector connector, {
  MobilePushService? companion,
  double width = 800,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: NgPushPreviewSettings(
            connectionId: 'conn-1',
            connector: connector,
            companion: companion ?? MobilePushService(supported: false),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

SwitchListTile _tile(WidgetTester tester, String key) =>
    tester.widget<SwitchListTile>(find.byKey(ValueKey(key)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = lookupAppLocalizations(const Locale('en'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    notificationPrefs.value = NotificationPrefs.defaults;
  });

  group('preference', () {
    test('previews default on, lock screen off; lock needs previews on', () {
      const d = NotificationPrefs.defaults;
      expect(d.pushPreviews, isTrue);
      expect(d.pushPreviewsLockScreen, isFalse);
      expect(d.pushLockScreen, isFalse);
      // Unchanged storage for anyone who never touches the switches.
      expect(d.toJson().containsKey('pushPreviews'), isFalse);
      expect(d.toJson().containsKey('pushPreviewsLockScreen'), isFalse);
      expect(NotificationPrefs.fromJson(d.toJson()).pushPreviews, isTrue);
      // Off is stored, and survives a reload.
      final off = d.copyWith(pushPreviews: false);
      expect(off.toJson()['pushPreviews'], isFalse);
      expect(NotificationPrefs.fromJson(off.toJson()).pushPreviews, isFalse);
      final lockOnly = off.copyWith(pushPreviewsLockScreen: true);
      expect(lockOnly.pushLockScreen, isFalse);
      expect(lockOnly.copyWith(pushPreviews: true).pushLockScreen, isTrue);
    });

    test('persists across restarts in the existing notification key', () async {
      await NotificationPrefsStore.setPushPreviews(true);
      await NotificationPrefsStore.setPushPreviewsLockScreen(true);
      final store = await SharedPreferences.getInstance();
      final raw =
          jsonDecode(store.getString(NotificationPrefsStore.storageKey)!)
              as Map<String, dynamic>;
      // Native push code reads exactly these keys headlessly. Previews on is
      // the default, so only the lock-screen opt-in is written.
      expect(raw.containsKey('pushPreviews'), isFalse);
      expect(raw['pushPreviewsLockScreen'], isTrue);
      notificationPrefs.value = NotificationPrefs.defaults; // "restart"
      await NotificationPrefsStore.load();
      expect(notificationPrefs.value.pushPreviews, isTrue);
      expect(notificationPrefs.value.pushLockScreen, isTrue);
      await NotificationPrefsStore.setPushPreviews(false);
      expect(
        jsonDecode(
          store.getString(NotificationPrefsStore.storageKey)!,
        )['pushPreviews'],
        isFalse,
      );
      notificationPrefs.value = NotificationPrefs.defaults;
      await NotificationPrefsStore.load();
      expect(notificationPrefs.value.pushPreviews, isFalse);
      expect(notificationPrefs.value.pushLockScreen, isFalse);
    });
  });

  group('settings', () {
    testWidgets('default on; without server support it says activity only', (
      tester,
    ) async {
      final connector = _Connector();
      await _pump(tester, connector);
      expect(_tile(tester, 'ng-push-previews').value, isTrue);
      // Turning off always works.
      expect(_tile(tester, 'ng-push-previews').onChanged, isNotNull);
      expect(_tile(tester, 'ng-push-previews-lock').onChanged, isNull);
      // No text can arrive, so the wording must not claim it does.
      expect(find.text(en.ng_push_previews_off_hint), findsOneWidget);
      expect(find.text(en.ng_push_previews_on_hint), findsNothing);
      expect(find.text(en.ng_push_previews_unavailable), findsOneWidget);
    });

    testWidgets('switched off, not offered without server support', (
      tester,
    ) async {
      notificationPrefs.value = NotificationPrefs.defaults.copyWith(
        pushPreviews: false,
      );
      await _pump(tester, _Connector());
      expect(_tile(tester, 'ng-push-previews').value, isFalse);
      expect(_tile(tester, 'ng-push-previews').onChanged, isNull);
      expect(_tile(tester, 'ng-push-previews-lock').onChanged, isNull);
      expect(find.text(en.ng_push_previews_off_hint), findsOneWidget);
    });

    testWidgets('on/off rebuilds wording, persists and clears visible text', (
      tester,
    ) async {
      final connector = _Connector(paired: true);
      await _pump(tester, connector);
      expect(find.text(en.ng_push_previews_unavailable), findsNothing);
      // On by default, with the lock-screen switch offered and off.
      expect(_tile(tester, 'ng-push-previews').value, isTrue);
      expect(_tile(tester, 'ng-push-previews-lock').value, isFalse);

      await tester.tap(find.byKey(const ValueKey('ng-push-previews')));
      await tester.pumpAndSettle();
      expect(notificationPrefs.value.pushPreviews, isFalse);
      expect(find.text(en.ng_push_previews_off_hint), findsOneWidget);
      expect(_tile(tester, 'ng-push-previews-lock').onChanged, isNull);
      expect(connector.cancels, 1);

      await tester.tap(find.byKey(const ValueKey('ng-push-previews')));
      await tester.pumpAndSettle();
      expect(notificationPrefs.value.pushPreviews, isTrue);
      expect(find.text(en.ng_push_previews_on_hint), findsOneWidget);
      expect(find.text(en.ng_push_previews_off_hint), findsNothing);
      expect(find.text(en.ng_push_previews_lock_off_hint), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-push-previews-lock')));
      await tester.pumpAndSettle();
      expect(notificationPrefs.value.pushLockScreen, isTrue);
      expect(find.text(en.ng_push_previews_lock_on_hint), findsOneWidget);
      expect(connector.cancels, 1);

      await tester.tap(find.byKey(const ValueKey('ng-push-previews')));
      await tester.pumpAndSettle();
      expect(notificationPrefs.value.pushPreviews, isFalse);
      // Lock-screen opt-in no longer applies, and its wording says so.
      expect(_tile(tester, 'ng-push-previews-lock').value, isFalse);
      expect(find.text(en.ng_push_previews_off_hint), findsOneWidget);
      expect(find.text(en.ng_push_previews_lock_off_hint), findsOneWidget);
      expect(connector.cancels, 2);

      final store = await SharedPreferences.getInstance();
      expect(
        jsonDecode(
          store.getString(NotificationPrefsStore.storageKey)!,
        )['pushPreviews'],
        isFalse,
      );
    });

    testWidgets('turning off stays possible after support disappears', (
      tester,
    ) async {
      notificationPrefs.value = NotificationPrefs.defaults.copyWith(
        pushPreviews: true,
        pushPreviewsLockScreen: true,
      );
      final connector = _Connector();
      await _pump(tester, connector);
      expect(_tile(tester, 'ng-push-previews').onChanged, isNotNull);
      expect(_tile(tester, 'ng-push-previews-lock').onChanged, isNotNull);
      await tester.tap(find.byKey(const ValueKey('ng-push-previews-lock')));
      await tester.pumpAndSettle();
      expect(notificationPrefs.value.pushPreviewsLockScreen, isFalse);
      expect(connector.cancels, 1);
      expect(_tile(tester, 'ng-push-previews').onChanged, isNotNull);
    });

    testWidgets('fits 320 px at 2x text with 48 dp targets', (tester) async {
      await _pump(tester, _Connector(), width: 320, textScale: 2);
      expect(tester.takeException(), isNull);
      for (final key in ['ng-push-previews', 'ng-push-previews-lock']) {
        expect(
          tester.getSize(find.byKey(ValueKey(key))).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    test('settings search finds both switches', () {
      final terms = ngPushPreviewTerms(en).toLowerCase();
      expect(terms, contains('message previews'));
      expect(terms, contains('lock screen'));
    });
  });

  group('companion', () {
    test('capability flag gates support', () {
      expect(MobilePushApi.supportsPreviews(_caps()), isTrue);
      expect(MobilePushApi.supportsPreviews(_caps(previews: false)), isFalse);
      expect(
        MobilePushApi.supportsPreviews({
          'previews': {
            'schema': 2,
            'kinds': ['turn_done'],
          },
        }),
        isFalse,
      );
    });

    late fixture.Fixture f;
    setUp(() async {
      f = fixture.Fixture();
      await f.setup();
    });
    tearDown(() => f.close());

    test('off: native and server stay exactly as before', () async {
      notificationPrefs.value = NotificationPrefs.defaults.copyWith(
        pushPreviews: false,
      );
      f.onCapabilities = (_) async => http.Response(jsonEncode(_caps()), 200);
      f.seed(active: true);
      await f.service.initialize(f.manager);
      expect(f.native['previews'], isFalse);
      expect(f.native['lock_previews'], isFalse);
      expect(f.service.serverPreviews, isTrue);
      expect(
        f.requests.where((r) => r.url.path.endsWith('/previews')),
        isEmpty,
      );
    });

    test('on: native display and the active server generation opt in', () async {
      final choices = <Map<String, dynamic>>[];
      f.onCapabilities = (_) async => http.Response(jsonEncode(_caps()), 200);
      f.onOther = (request) async {
        expect(request.method, 'POST');
        expect(
          request.url.path,
          '/dash/api/plugins/mobile-push/registrations/fixture-installation/previews',
        );
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        choices.add(body);
        return http.Response(jsonEncode(body), 200);
      };
      f.seed(active: true);
      await f.service.initialize(f.manager);
      notificationPrefs.value = notificationPrefs.value.copyWith(
        pushPreviews: true,
        pushPreviewsLockScreen: true,
      );
      await f.service.refresh();
      await f.service.syncPreferences(notificationPrefs.value);
      expect(f.native['previews'], isTrue);
      expect(f.native['lock_previews'], isTrue);
      expect(choices, [
        {'generation': 7, 'previews': true},
      ]);
      notificationPrefs.value = notificationPrefs.value.copyWith(
        pushPreviews: false,
      );
      await f.service.refresh();
      await f.service.syncPreferences(notificationPrefs.value);
      expect(f.native['previews'], isFalse);
      expect(f.native['lock_previews'], isFalse);
      expect(choices.last, {'generation': 7, 'previews': false});
    });

    test('old server: no preview request, update note instead', () async {
      f.onCapabilities = (_) async =>
          http.Response(jsonEncode(_caps(previews: false)), 200);
      f.onOther = (_) async => fail('old servers get no preview call');
      f.seed(active: true);
      notificationPrefs.value = notificationPrefs.value.copyWith(
        pushPreviews: true,
      );
      await f.service.initialize(f.manager);
      expect(f.service.serverPreviews, isFalse);
      expect(f.service.active, isTrue);
    });

    test('disable clears server support and preview sync state', () async {
      f.onCapabilities = (_) async => http.Response(jsonEncode(_caps()), 200);
      f.seed(active: true);
      await f.service.initialize(f.manager);
      expect(f.service.serverPreviews, isTrue);
      await f.service.disable();
      expect(f.service.serverPreviews, isNull);
      expect(f.native['enabled'], isFalse);
    });
  });

  test(
    'connector cancelVisible is a no-op without the native channel',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(ConnectorPush.channelName),
            null,
          );
      await ConnectorPush.forTest().cancelVisible();
    },
  );
}
