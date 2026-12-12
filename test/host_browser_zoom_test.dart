// Synthetic browser frames only. Never connects to a real browser or gateway.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/ui/host_browser_page.dart';
import 'package:hermes_android/nextgen/ui/host_browser_image_viewer.dart';
import 'package:image/image.dart' as img;
import 'support/discover_responsive_capture.dart';

const tabA = HostBrowserTab(
  id: 'a',
  owner: 'profile',
  url: 'https://example.invalid',
  title: 'Synthetic grid',
);
const tabB = HostBrowserTab(
  id: 'b',
  owner: 'profile',
  url: 'https://example.invalid/b',
  title: 'Second fixture',
);
final syntheticPng = makeSyntheticFrame();
Uint8List makeSyntheticFrame() {
  final image = img.Image(width: 640, height: 320);
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final cell = (x ~/ 80 + y ~/ 80) % 2;
      image.setPixelRgb(
        x,
        y,
        cell == 0 ? 24 : 75,
        cell == 0 ? 46 : 110,
        cell == 0 ? 74 : 155,
      );
    }
  }
  img.drawString(
    image,
    'SYNTHETIC ZOOM FIXTURE',
    font: img.arial24,
    x: 18,
    y: 12,
  );
  for (var index = 0; index < 8; index++) {
    img.drawString(
      image,
      '${index + 1}',
      font: img.arial48,
      x: index * 80 + 24,
      y: 140,
    );
  }
  return Uint8List.fromList(img.encodePng(image));
}

class ZoomHostFixture implements HostBrowserSource {
  int version = 0;
  int width = 1280;
  int height = 640;
  bool inputAllowed = true;
  List<HostBrowserTab> open = [tabA];
  Completer<void>? hold;
  Completer<void>? holdInput;
  Object? frameError;
  final inputs = <(String, HostBrowserInput)>[];
  final widths = <int>[];
  @override
  Future<HostBrowserStatus> status() async => HostBrowserStatus(
    installed: true,
    configured: true,
    reachable: true,
    browserRunning: true,
    input: inputAllowed,
  );
  @override
  Future<List<HostBrowserTab>> tabs() async => open;
  @override
  Future<HostBrowserFrame?> frame(
    HostBrowserTab tab, {
    String? etag,
    required int width,
  }) async {
    widths.add(width);
    final error = frameError;
    await hold?.future;
    if (error != null) throw error;
    return HostBrowserFrame(
      bytes: syntheticPng,
      etag: '"${version++}"',
      width: this.width,
      height: height,
    );
  }

  @override
  Future<void> input(HostBrowserTab tab, HostBrowserInput input) async {
    inputs.add((tab.id, input));
    await holdInput?.future;
  }
}

Finder key(String value) => find.byKey(ValueKey(value));
Widget zoomApp(Widget child, {Locale locale = const Locale('en')}) =>
    MaterialApp(
      theme: ThemeData(
        fontFamily: 'Geist',
        fontFamilyFallback: const ['BrowserArabic'],
      ),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (_, child) => NgLocalizationScope(child: child!),
      home: RepaintBoundary(key: const ValueKey('zoom-capture'), child: child),
    );
Future<void> showZoom(WidgetTester tester, ZoomHostFixture host) async {
  await tester.pumpWidget(zoomApp(NgHostBrowserPage(source: host)));
  await tester.pump();
  await tester.pump();
}

Future<void> closeZoom(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

Future<void> pinch(WidgetTester tester, {double distance = 100}) async {
  final center = tester.getCenter(key('host-browser-frame'));
  final first = await tester.startGesture(
    center - const Offset(25, 0),
    pointer: 1,
  );
  final second = await tester.startGesture(
    center + const Offset(25, 0),
    pointer: 2,
  );
  await tester.pump();
  await first.moveTo(center - Offset(distance, 0));
  await second.moveTo(center + Offset(distance, 0));
  await tester.pump();
  await first.up();
  await second.up();
  await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 20));
}

double renderedScale(WidgetTester tester) => tester
    .renderObject(key('host-browser-frame'))
    .getTransformTo(null)
    .getMaxScaleOnAxis();

Matrix4 viewMatrix(WidgetTester tester) =>
    tester.widget<Transform>(key('host-browser-transform')).transform.clone();
Future<void> clickZoom(WidgetTester tester, String name) async {
  await tester.tap(key('host-browser-$name'));
  await tester.pump();
}

Future<void> enableControl(WidgetTester tester) async =>
    clickZoom(tester, 'control');
Future<void> sendWheel(WidgetTester tester, double dy) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: tester.getCenter(key('host-browser-viewport')),
      scrollDelta: Offset(0, dy),
      kind: PointerDeviceKind.mouse,
    ),
  );
}

Future<void> captureZoom(WidgetTester tester, String name) async {
  final directory = Platform.environment['ARES_BROWSER_ZOOM_CAPTURE'];
  if (directory == null) return;
  await tester.runAsync(
    () => precacheImage(
      MemoryImage(syntheticPng),
      tester.element(key('host-browser-frame')),
    ),
  );
  await tester.pump();
  await tester.ensureVisible(key('host-browser-zoom-toolbar'));
  await tester.pumpAndSettle();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    key('zoom-capture'),
  );
  await tester.runAsync(() async {
    final picture = await boundary.toImage(pixelRatio: 2);
    final png = await picture.toByteData(format: ui.ImageByteFormat.png);
    await Directory(directory).create(recursive: true);
    await File('$directory/$name.png').writeAsBytes(png!.buffer.asUint8List());
    picture.dispose();
  });
}

void main() {
  setUpAll(() async {
    await loadResponsiveCaptureFonts();
    final arabic = File('/System/Library/Fonts/GeezaPro.ttc');
    if (arabic.existsSync()) {
      await (FontLoader('BrowserArabic')..addFont(
            Future.value(ByteData.sublistView(await arabic.readAsBytes())),
          ))
          .load();
    }
  });
  testWidgets(
    'pinch changes the visible remote image scale without remote input',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      final before = renderedScale(tester);
      await pinch(tester);
      expect(renderedScale(tester), greaterThan(before * 1.5));
      expect(host.inputs, isEmpty);
      await closeZoom(tester);
    },
  );
  testWidgets(
    'buttons clamp 1x to 4x, pan is bounded, reset recentres; synthetic captures',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      expect(viewMatrix(tester).isIdentity(), isTrue);
      await captureZoom(tester, '01-fit-synthetic');
      for (var n = 0; n < 6; n++) {
        await clickZoom(tester, 'zoom-in');
      }
      expect(viewMatrix(tester).getMaxScaleOnAxis(), 4);
      expect(
        tester.widget<IconButton>(key('host-browser-zoom-in')).onPressed,
        isNull,
      );
      await captureZoom(tester, '02-zoom-synthetic');
      final rect = tester.getRect(key('host-browser-viewport'));
      await tester.dragFrom(rect.center, const Offset(-90, -50));
      await tester.pump();
      await captureZoom(tester, '03-pan-synthetic');
      await tester.dragFrom(rect.center, const Offset(10000, 10000));
      await tester.pump();
      var matrix = viewMatrix(tester);
      expect(matrix.entry(0, 3), inInclusiveRange(-rect.width * 3, 0));
      expect(matrix.entry(1, 3), inInclusiveRange(-rect.height * 3, 0));
      expect(matrix.storage.every((n) => n.isFinite), isTrue);
      await clickZoom(tester, 'zoom-reset');
      expect(viewMatrix(tester).isIdentity(), isTrue);
      await captureZoom(tester, '04-reset-synthetic');
      expect(
        tester.widget<IconButton>(key('host-browser-zoom-out')).onPressed,
        isNull,
      );
      expect(host.inputs, isEmpty);
      await closeZoom(tester);
    },
  );

  testWidgets(
    'same tab fresh frames retain transform without gesture capture bursts',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      final calls = host.widths.length;
      await clickZoom(tester, 'zoom-in');
      await tester.dragFrom(
        tester.getCenter(key('host-browser-viewport')),
        const Offset(-20, -10),
      );
      await tester.pump();
      final matrix = viewMatrix(tester).storage.toList();
      expect(host.widths.length, calls);
      for (var n = 0; n < 4; n++) {
        await tester.pump(NgHostBrowserPage.fastPoll);
        await tester.pump();
        expect(viewMatrix(tester).storage, matrix);
      }
      expect(host.widths.length, greaterThan(calls));
      expect(host.widths.toSet().length, lessThanOrEqualTo(2));
      expect(host.widths.every((w) => w >= 320 && w <= 1600), isTrue);
      await closeZoom(tester);
    },
  );

  testWidgets(
    'control click inverts zoom and pan once, including outer letterboxing',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      await enableControl(tester);
      await clickZoom(tester, 'zoom-in');
      await clickZoom(tester, 'zoom-in');
      await clickZoom(tester, 'local-pan');
      final viewport = tester.getRect(key('host-browser-viewport'));
      await tester.dragFrom(viewport.center, const Offset(-45, -25));
      await tester.pump();
      expect(
        host.inputs,
        isEmpty,
        reason: 'Move mode is purely local, even with Control enabled',
      );
      final before = viewMatrix(tester);
      await clickZoom(tester, 'remote-pointer');
      expect(viewMatrix(tester).storage, before.storage);
      final sourcePoint = Offset(viewport.width * 0.6, viewport.height * 0.6);
      final displayPoint = MatrixUtils.transformPoint(before, sourcePoint);
      expect((Offset.zero & viewport.size).contains(displayPoint), isTrue);
      await tester.tapAt(viewport.topLeft + displayPoint);
      expect(
        host.inputs,
        isEmpty,
        reason: 'No remote action before double-tap ambiguity expires',
      );
      await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
      final click = host.inputs.single.$2 as HostBrowserClick;
      expect(click.x, closeTo(0.6, 0.000001));
      expect(click.y, closeTo(0.6, 0.000001));
      // The centred screenshot leaves a horizontal margin in this fixture.
      expect(viewport.left, greaterThan(12));
      await tester.tapAt(Offset(viewport.left - 8, viewport.center.dy));
      await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
      expect(
        host.inputs.length,
        1,
        reason: 'Off-image/letterbox touches never clamp into a host click',
      );
      await closeZoom(tester);
    },
  );

  testWidgets(
    'control pinch, stationary two fingers and double tap never send input',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      await enableControl(tester);
      await pinch(tester);
      expect(viewMatrix(tester).getMaxScaleOnAxis(), greaterThan(1));
      final center = tester.getCenter(key('host-browser-viewport'));
      final first = await tester.startGesture(
        center - const Offset(10, 0),
        pointer: 7,
      );
      final second = await tester.startGesture(
        center + const Offset(10, 0),
        pointer: 8,
      );
      await second.up();
      await first.up();
      await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center);
      await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
      expect(viewMatrix(tester).isIdentity(), isTrue);
      expect(host.inputs, isEmpty);
      await closeZoom(tester);
    },
  );

  testWidgets(
    'wheel routing is explicit, ctrl wheel and pinch cancel batched host input',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      await enableControl(tester);
      await sendWheel(tester, 70);
      await pinch(tester);
      expect(
        host.inputs,
        isEmpty,
        reason: 'The first finger cancels a pending wheel batch',
      );
      await sendWheel(tester, 45);
      await tester.pump(const Duration(milliseconds: 151));
      expect((host.inputs.single.$2 as HostBrowserScroll).dy, 45);
      host.inputs.clear();
      await clickZoom(tester, 'zoom-reset');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await sendWheel(tester, -120);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump(const Duration(milliseconds: 151));
      expect(viewMatrix(tester).getMaxScaleOnAxis(), greaterThan(1));
      expect(host.inputs, isEmpty);
      await clickZoom(tester, 'local-pan');
      await sendWheel(tester, 30);
      await tester.pump(const Duration(milliseconds: 151));
      expect(host.inputs, isEmpty);
      await closeZoom(tester);
    },
  );

  testWidgets('trackpad pan/zoom is local even with Control enabled', (
    tester,
  ) async {
    final host = ZoomHostFixture();
    await showZoom(tester, host);
    await enableControl(tester);
    final center = tester.getCenter(key('host-browser-viewport'));
    await tester.sendEventToBinding(
      PointerPanZoomStartEvent(position: center, pointer: 90),
    );
    await tester.sendEventToBinding(
      PointerPanZoomUpdateEvent(
        position: center,
        pointer: 90,
        pan: const Offset(-30, -20),
        panDelta: const Offset(-30, -20),
        scale: 2,
      ),
    );
    await tester.sendEventToBinding(
      PointerPanZoomEndEvent(position: center, pointer: 90),
    );
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
    expect(viewMatrix(tester).getMaxScaleOnAxis(), 2);
    expect(host.inputs, isEmpty);
    await closeZoom(tester);
  });

  testWidgets('viewport resize and remote geometry changes reset to fit', (
    tester,
  ) async {
    final host = ZoomHostFixture();
    await showZoom(tester, host);
    await clickZoom(tester, 'zoom-in');
    host.height = 1280;
    await tester.pump(NgHostBrowserPage.fastPoll);
    await tester.pump();
    expect(viewMatrix(tester).isIdentity(), isTrue);
    await clickZoom(tester, 'zoom-in');
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pump();
    expect(viewMatrix(tester).isIdentity(), isTrue);
    expect(tester.takeException(), isNull);
    await closeZoom(tester);
  });

  testWidgets(
    'tab and source-owner changes reset, late old frames cannot replace the new owner',
    (tester) async {
      final host = ZoomHostFixture()..open = [tabA, tabB];
      await showZoom(tester, host);
      await clickZoom(tester, 'zoom-in');
      await tester.tap(key('host-browser-tabs'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Second fixture'),
      );
      await tester.pumpAndSettle();
      expect(viewMatrix(tester).isIdentity(), isTrue);
      await enableControl(tester);
      await clickZoom(tester, 'zoom-in');
      host.hold = Completer<void>();
      await tester.pump(NgHostBrowserPage.fastPoll);
      final next = ZoomHostFixture();
      await tester.pumpWidget(zoomApp(NgHostBrowserPage(source: next)));
      await tester.pump();
      await tester.pump();
      expect(viewMatrix(tester).isIdentity(), isTrue);
      expect(tester.widget<Switch>(key('host-browser-control')).value, isFalse);
      await clickZoom(tester, 'zoom-in');
      final matrix = viewMatrix(tester).storage.toList();
      host.hold!.complete();
      await tester.pump();
      await tester.pump();
      expect(viewMatrix(tester).storage, matrix);
      expect(find.text('Synthetic grid'), findsOneWidget);
      expect(host.inputs, isEmpty);
      expect(next.inputs, isEmpty);
      await closeZoom(tester);
    },
  );

  testWidgets(
    'watch permission stays disabled and pending taps are cancelled on disposal',
    (tester) async {
      final host = ZoomHostFixture()..inputAllowed = false;
      await showZoom(tester, host);
      expect(key('host-browser-control'), findsNothing);
      expect(key('host-browser-remote-pointer'), findsNothing);
      await pinch(tester);
      expect(viewMatrix(tester).getMaxScaleOnAxis(), greaterThan(1));
      expect(host.inputs, isEmpty);
      await closeZoom(tester);
      final controlled = ZoomHostFixture();
      await showZoom(tester, controlled);
      await enableControl(tester);
      await tester.tapAt(tester.getCenter(key('host-browser-viewport')));
      await closeZoom(tester);
      expect(controlled.inputs, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final locale in [const Locale('ar'), const Locale('de')]) {
    testWidgets(
      'zoom hit targets remain separate at 320px and 2x text in $locale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final host = ZoomHostFixture();
        await tester.pumpWidget(
          zoomApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 740),
                textScaler: TextScaler.linear(2),
              ),
              child: NgHostBrowserPage(source: host),
            ),
            locale: locale,
          ),
        );
        await tester.pump();
        await tester.pump();
        await enableControl(tester);
        await clickZoom(tester, 'zoom-in');
        final buttons = [
          'zoom-in',
          'zoom-out',
          'zoom-reset',
          'local-pan',
          'remote-pointer',
        ];
        final rectangles = [
          for (final button in buttons)
            tester.getRect(key('host-browser-$button')),
        ];
        for (var n = 0; n < rectangles.length; n++) {
          expect(rectangles[n].width, greaterThanOrEqualTo(48));
          expect(rectangles[n].height, greaterThanOrEqualTo(48));
          for (var m = n + 1; m < rectangles.length; m++) {
            expect(rectangles[n].overlaps(rectangles[m]), isFalse);
          }
        }
        expect(tester.takeException(), isNull);
        await captureZoom(tester, 'narrow-$locale-synthetic');
        await closeZoom(tester);
      },
    );
  }

  testWidgets(
    'queued remote clicks cannot use superseded frame geometry or source owners',
    (tester) async {
      for (final replaceOwner in [false, true]) {
        final host = ZoomHostFixture()..holdInput = Completer<void>();
        await showZoom(tester, host);
        await enableControl(tester);
        final center = tester.getCenter(key('host-browser-viewport'));
        await tester.tapAt(center);
        await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
        expect(host.inputs.length, 1);
        await tester.tapAt(center + const Offset(30, 0));
        await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 1));
        expect(
          host.inputs.length,
          1,
          reason: 'The second send is still queued',
        );
        final replacement = ZoomHostFixture();
        if (replaceOwner) {
          await tester.pumpWidget(
            zoomApp(NgHostBrowserPage(source: replacement)),
          );
        } else {
          host.height = 1280;
          await tester.pump(NgHostBrowserPage.fastPoll);
        }
        await tester.pump();
        await tester.pump();
        host.holdInput!.complete();
        await tester.pump();
        await tester.pump();
        expect(
          host.inputs.length,
          1,
          reason: 'Stale queued coordinates must be dropped',
        );
        expect(replacement.inputs, isEmpty);
        await closeZoom(tester);
      }
    },
  );

  testWidgets(
    'late tab-closed reply for old image never removes the selected tab',
    (tester) async {
      final host = ZoomHostFixture()..open = [tabA, tabB];
      await showZoom(tester, host);
      host.hold = Completer<void>();
      host.frameError = const HostBrowserException(404, 'closed');
      await tester.pump(NgHostBrowserPage.fastPoll);
      await tester.tap(key('host-browser-tabs'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Second fixture'),
      );
      await tester.pump();
      host.frameError = null;
      host.hold!.complete();
      host.hold = null;
      await tester.pumpAndSettle();
      expect(find.text('Second fixture'), findsOneWidget);
      expect(key('host-browser-frame'), findsOneWidget);
      expect(key('host-browser-error'), findsNothing);
      await closeZoom(tester);
    },
  );

  test('trackpad movement uses the same inverse as direct taps after zoom', () {
    final transform = HostBrowserViewTransform(
      const Size(400, 300),
      const Rect.fromLTWH(0, 50, 400, 200),
    );
    transform.place(2, const Offset(-80, -100));
    final next = transform.moveCursor(
      const Offset(0.25, 0.5),
      const Offset(40, -20),
    );
    expect(next.dx, closeTo(0.30, 0.000001));
    expect(next.dy, closeTo(0.45, 0.000001));
    expect(transform.project(next), const Offset(160, 180));
    final edge = transform.moveCursor(next, const Offset(999999, 999999));
    expect(edge.dx, inInclusiveRange(0, 1));
    expect(edge.dy, inInclusiveRange(0, 1));
    transform.dispose();
  });

  testWidgets(
    'trackpad drag moves only the cursor and Click sends its precise point',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      expect(key('host-browser-trackpad'), findsNothing);
      await enableControl(tester);
      final size = tester.getSize(key('host-browser-viewport'));
      await tester.ensureVisible(key('host-browser-trackpad'));
      final gesture = await tester.startGesture(
        tester.getCenter(key('host-browser-trackpad')),
      );
      await gesture.moveBy(const Offset(20, -10));
      await gesture.up();
      await tester.pump();
      expect(host.inputs, isEmpty);
      await tester.ensureVisible(key('host-browser-trackpad-click'));
      await tester.tap(key('host-browser-trackpad-click'));
      await tester.pump();
      final click = host.inputs.single.$2 as HostBrowserClick;
      expect(click.x, closeTo(0.5 + 20 / size.width, 0.000001));
      expect(click.y, closeTo(0.5 - 10 / size.height, 0.000001));
      await closeZoom(tester);
    },
  );

  testWidgets(
    'trackpad tap clicks once and cancellation or multiple fingers never click',
    (tester) async {
      final host = ZoomHostFixture();
      await showZoom(tester, host);
      await enableControl(tester);
      await tester.ensureVisible(key('host-browser-trackpad'));
      final center = tester.getCenter(key('host-browser-trackpad'));
      final first = await tester.startGesture(center, pointer: 11);
      final second = await tester.startGesture(
        center + const Offset(20, 0),
        pointer: 12,
      );
      await second.up();
      await first.up();
      await tester.pump();
      expect(host.inputs, isEmpty);
      final cancelled = await tester.startGesture(center, pointer: 13);
      await cancelled.cancel();
      await tester.pump();
      expect(host.inputs, isEmpty);
      await tester.tapAt(center);
      await tester.pump();
      expect(
        host.inputs.where((row) => row.$2 is HostBrowserClick),
        hasLength(1),
      );
      await closeZoom(tester);
    },
  );

  test(
    'letterboxed image mapping rejects margins and inverts one transform',
    () {
      final transform = HostBrowserViewTransform(
        const Size(400, 300),
        const Rect.fromLTWH(0, 50, 400, 200),
      );
      expect(transform.fraction(const Offset(10, 20)), isNull);
      transform.place(2, const Offset(-80, -100));
      final fraction = transform.fraction(const Offset(120, 200))!;
      expect(fraction.dx, closeTo(0.25, 0.000001));
      expect(fraction.dy, closeTo(0.5, 0.000001));
      transform.place(9, const Offset(99999, -99999));
      expect(transform.scale, 4);
      transform.place(0.1, const Offset(99999, -99999));
      expect(transform.value.isIdentity(), isTrue);
      transform.dispose();
    },
  );
}
