// First-run setup opens NextGen setup with the large Ares brand.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/android_launch_intent_service.dart';
import 'package:hermes_android/core/services/android_share_intent_service.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/main.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/ui/brand.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _brand = ValueKey('setup-brand-header');

Future<void> _launch(
  WidgetTester tester,
  Map<String, Object> initial, {
  Size size = const Size(393, 852),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  // The guided first run (first_run_onboarding_test.dart) is done: this
  // covers the connect form it hands over to.
  SharedPreferences.setMockInitialValues({
    'ng_first_run_done': true,
    ...initial,
  });
  await tester.pumpWidget(const StartupApp());
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const shareChannel = MethodChannel(AndroidShareIntentService.channelName);
  const launchChannel = MethodChannel(AndroidLaunchIntentService.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    messenger.setMockMethodCallHandler(shareChannel, (_) async => null);
    messenger.setMockMethodCallHandler(launchChannel, (_) async => null);
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(shareChannel, null);
    messenger.setMockMethodCallHandler(launchChannel, null);
  });

  testWidgets('fresh install opens NextGen setup with the Ares brand header', (
    tester,
  ) async {
    await _launch(tester, {});
    expect(find.byType(NextGenHome), findsOneWidget);
    expect(find.byKey(_brand), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_brand),
        matching: find.byType(NgBrandLogo),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(_brand),
        matching: find.byType(NgBrandWordmark),
      ),
      findsOneWidget,
    );
    expect(find.text('ARES'), findsOneWidget);
    // The brand sits above the welcome title.
    final brandBottom = tester.getBottomLeft(find.byKey(_brand)).dy;
    expect(
      tester.getTopLeft(find.text('Welcome to Ares')).dy,
      greaterThan(brandBottom),
    );
    expect(
      tester.getSize(find.byType(NgBrandLogo)).width,
      greaterThanOrEqualTo(72),
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('NextGen setup fits ${size.width.toInt()}x'
        '${size.height.toInt()} at 2x text', (tester) async {
      await _launch(tester, {}, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
      final header = tester.getRect(find.byKey(_brand));
      expect(header.left, greaterThanOrEqualTo(0));
      expect(header.right, lessThanOrEqualTo(size.width));
      final logo = tester.getRect(find.byType(NgBrandLogo));
      expect(logo.left, greaterThanOrEqualTo(0));
      expect(logo.right, lessThanOrEqualTo(size.width));
      // The rest of setup stays reachable by scrolling.
      await tester.scrollUntilVisible(
        find.text('Dashboard address'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('desktop setup shows the larger brand', (tester) async {
    await _launch(tester, {}, size: const Size(1280, 900));
    expect(tester.getSize(find.byType(NgBrandLogo)).width, greaterThan(120));
    expect(tester.takeException(), isNull);
  });
}
