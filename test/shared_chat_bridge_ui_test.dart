import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/nextgen/data/shared_chat_bridge.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/shared_chat_bridge_fixture.dart';

Future<void> _fonts() async {
  for (final entry in <String, List<String>>{
    'Geist': [
      'assets/fonts/geist/Geist-Regular.ttf',
      'assets/fonts/geist/Geist-Medium.ttf',
      'assets/fonts/geist/Geist-SemiBold.ttf',
    ],
    'GeistMono': [
      'assets/fonts/geist/GeistMono-Regular.ttf',
      'assets/fonts/geist/GeistMono-Medium.ttf',
    ],
    'Cinzel': ['assets/fonts/Cinzel-Variable.ttf'],
    'Roboto': ['assets/fonts/geist/Geist-Regular.ttf'],
    'CupertinoSystemText': ['assets/fonts/geist/Geist-Regular.ttf'],
  }.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(File(file).readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }
  final sdk =
      Platform.environment['FLUTTER_ROOT'] ??
      File(
        '/opt/homebrew/bin/flutter',
      ).resolveSymbolicLinksSync().split('/bin/flutter').first;
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File(
        '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytes().then(ByteData.sublistView),
    );
  await icons.load();
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 32; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final directory = Platform.environment['ARES_SHARED_SCREENSHOT_DIR'];
  if (directory == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shared-proof')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    expect(image.width, 430);
    expect(image.height, 1100);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$directory/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? previous;
  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
  });
  tearDown(() {
    HttpOverrides.global = previous;
    HermesSignInVault.resetForTesting();
  });

  testWidgets(
    'normal composer opens disabled setup; explicit consent/targets enable with readback; truthful published-core prerequisite',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = SharedBridgeFixture()..enabled = false;
      await tester.runAsync(() async {
        await _fonts();
        await f.start();
      });
      await tester.pumpWidget(
        RepaintBoundary(key: const ValueKey('shared-proof'), child: f.view()),
      );
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('shared-bot-setup')));
      await _settle(tester);
      expect(find.text(ngL.ng_shared_disabled), findsOneWidget);
      expect(find.text(ngL.ng_shared_prerequisite), findsOneWidget);
      expect(f.server.calls('chat.bridge.settings'), isEmpty);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'ops'));
      await tester.ensureVisible(
        find.byKey(const ValueKey('shared-bot-consent')),
      );
      await tester.tap(find.byKey(const ValueKey('shared-bot-consent')));
      await tester.pump();
      await tester.ensureVisible(
        find.byKey(const ValueKey('shared-bot-enable')),
      );
      await tester.tap(find.byKey(const ValueKey('shared-bot-enable')));
      await _settle(tester);
      expect(f.server.calls('chat.bridge.settings'), hasLength(1));
      expect(
        f.chat.botTurnMode,
        NgBotTurnMode.serverShared,
        reason:
            'settings=${f.server.calls('chat.bridge.settings')} runtime=${f.server.calls('runtime.describe')} '
            'error=${find.byKey(const ValueKey('shared-bot-setup-error')).evaluate().map((e) => (e.widget as Text).data).toList()}',
      );
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(0);
      await tester.pump();
      expect(find.text(ngL.ng_shared_enabled), findsOneWidget);
      expect(find.text(ngL.ng_save), findsOneWidget);
      expect(f.server.calls('runtime.describe').last, isEmpty);
      expect(f.server.calls('plugins.manage'), isEmpty);
      expect(f.server.calls('prompt.submit'), isEmpty);
      // Full production setup, with the applied server state read back.
      await _capture(tester, 'setup');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(f.close);
    },
  );

  testWidgets(
    'real shared child reply/receipt renders, original document reads authorised bytes; account mutation scrubs modal data',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = SharedBridgeFixture()
        ..published = true
        ..renderReplies = true;
      await tester.runAsync(() async {
        await _fonts();
        await f.start();
      });
      await tester.pumpWidget(
        RepaintBoundary(key: const ValueKey('shared-proof'), child: f.view()),
      );
      await _settle(tester);
      expect(
        find.text(
          'Operations reply: this dedicated turn has its own shared snapshot.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Selected model reply stays in the main chat.'),
        findsOneWidget,
      );
      expect(find.text(ngL.ng_shared_receipt(3, 395, 2)), findsOneWidget);
      expect(find.text(ngL.ng_shared_legacy), findsNothing);
      await _capture(tester, 'shared-reply');
      final document = find.widgetWithText(ActionChip, 'notes.txt');
      await tester.ensureVisible(document);
      await tester.tap(document);
      await _settle(tester);
      expect(find.text('DOCUMENT_BYTES_SHARED_WITH_OPS'), findsOneWidget);
      expect(f.server.calls('chat.bridge.attachment'), hasLength(1));
      final barrier = ConnectionMutationBarrier.begin([
        f.gateway.connection.id,
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('DOCUMENT_BYTES_SHARED_WITH_OPS'), findsNothing);
      barrier.release();
      await tester.pump();
      expect(
        find.text('DOCUMENT_BYTES_SHARED_WITH_OPS'),
        findsNothing,
      ); // A→B→A cannot revive the old preview
      expect(f.server.calls('prompt.submit'), isEmpty);
      expect(f.server.calls('session.create'), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(f.close);
      expect(tester.takeException(), isNull);
    },
  );
}
