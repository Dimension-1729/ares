import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadResponsiveCaptureFonts() async {
  for (final entry in {
    'Geist': 'assets/fonts/geist/Geist-Regular.ttf',
    'GeistMono': 'assets/fonts/geist/GeistMono-Regular.ttf',
    'MaterialIcons':
        '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final data = await File(entry.value).readAsBytes();
    await (FontLoader(
      entry.key,
    )..addFont(Future.value(ByteData.sublistView(data)))).load();
  }
  // Headless Flutter has no Android system font fallback for Arabic captures.
  final arabic = File('/System/Library/Fonts/SFArabic.ttf');
  if (await arabic.exists()) {
    final data = await arabic.readAsBytes();
    await (FontLoader(
      'AresCaptureArabic',
    )..addFont(Future.value(ByteData.sublistView(data)))).load();
  }
}

Future<Uint8List> captureResponsiveWidget(
  WidgetTester tester,
  GlobalKey key,
  String name,
) async {
  late Uint8List captured;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    captured = bytes!.buffer.asUint8List();
    if (Platform.environment['DISCOVER_CAPTURE_STAGE'] != null) {
      final dir = Directory('artifacts/discover-responsive')
        ..createSync(recursive: true);
      await File('${dir.path}/$name.png').writeAsBytes(captured);
    }
    image.dispose();
  });
  return captured;
}
