import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Room conversations now open at the latest message with controls folded.
/// Exercise their real Info entry before scrolling, rather than assuming a
/// single settings-first Scrollable shared with the pinned message composer.
Future<void> scrollRoomTarget(
  WidgetTester tester,
  Finder target,
  double delta, {
  Finder? scrollable,
  int maxScrolls = 80,
}) async {
  final info = find.byKey(const Key('room-conversation-info'));
  if (info.evaluate().isNotEmpty) {
    await tester.tap(info);
    await tester.pumpAndSettle();
    scrollable = find
        .descendant(
          of: find.byKey(const Key('room-conversation-list')),
          matching: find.byType(Scrollable),
        )
        .first;
    delta = delta.abs();
  }
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: scrollable,
    maxScrolls: maxScrolls,
  );
}
