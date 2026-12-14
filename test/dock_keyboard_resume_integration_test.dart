import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/widgets/keyboard_room.dart';
import 'package:hermes_android/nextgen/ui/session_dock.dart';

void main() {
  testWidgets('dock height respects reconciled inset, not stale raw View', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    tester.view.viewPadding = const FakeViewPadding(bottom: 32);
    addTearDown(tester.view.reset);
    const channel = MethodChannel('com.hermesagent.ares/viewport');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => {'visible': false, 'bottomInset': 0.0},
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    double? height;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        builder: (context, child) => KeyboardInsetGuard(child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              height = ngAboveComposerMaxHeight(
                context,
                fraction: 0.25,
                withKeyboard: 0.1,
              );
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    expect(height, closeTo(50, 0.01));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(
      tester.view.viewInsets.bottom,
      300,
      reason: 'engine metric is stale',
    );
    expect(height, closeTo(200, 0.01), reason: 'guard overrides raw fallback');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
