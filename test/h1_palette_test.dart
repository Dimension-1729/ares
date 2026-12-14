import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/widgets/command_palette.dart';

const actions = [
  PaletteAction(
    id: 'a',
    label: 'Options',
    keywords: ['cache', 'warm'],
    icon: Icons.settings,
  ),
  PaletteAction(id: 'b', label: 'Cache stays warm', icon: Icons.settings),
  PaletteAction(id: 'c', label: 'Cache warm', icon: Icons.settings),
  PaletteAction(
    id: 'd',
    label: 'Warm tea',
    hint: 'cache',
    icon: Icons.settings,
  ),
  PaletteAction(id: 'e', label: 'Cache', icon: Icons.settings),
];

void main() {
  test('all terms must match and visible words outrank hints and keywords', () {
    expect(rankPaletteActions(actions, ' CACHE   warm ').map((a) => a.id), [
      'c',
      'b',
      'a',
      'd',
    ]);
    expect(rankPaletteActions(actions, 'warm cache').map((a) => a.id), [
      'b',
      'c',
      'a',
      'd',
    ]);
    expect(rankPaletteActions(actions, ''), actions);
  });

  testWidgets('keyboard selects a ranked result in a wide window', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: CommandPalette(
          actions: actions,
          onSelected: (a) => selected = a.id,
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'cache warm');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, 'b');
  });

  testWidgets('pasted stored id opens by touch above the phone keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 600);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: CommandPalette(
          actions: actions,
          rawSessionLabel: 'Open a chat',
          onSelected: (a) => selected = a.id,
        ),
      ),
    );
    await tester.pump();
    const id = '20261210_123456_ab12cd';
    await tester.enterText(find.byType(TextField), id);
    await tester.pump();
    expect(find.text('Open a chat').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Open a chat'));
    await tester.pump();
    expect(selected, 'session:$id');
    expect(tester.takeException(), isNull);
  });
}
