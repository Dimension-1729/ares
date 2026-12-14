import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'discover_responsive_capture.dart' show loadResponsiveCaptureFonts;

Future<void> loadMoreCaptureFonts() async {
  if (Platform.environment['MORE_CAPTURE'] != null) {
    await loadResponsiveCaptureFonts();
  }
}

Future<void> captureMoreWidget(
  WidgetTester tester,
  GlobalKey key,
  String name,
) async {
  if (Platform.environment['MORE_CAPTURE'] == null) return;
  // Capture settled Material labels, not their intermediate floating frames.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('artifacts/more-search-tailnet')
      ..createSync(recursive: true);
    await File(
      '${directory.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
