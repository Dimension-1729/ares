import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/latex_math.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('math rules inherit ambient ink in ${brightness.name}', (
      tester,
    ) async {
      final theme = ThemeData(brightness: brightness);
      final ink = theme.colorScheme.secondary;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: DefaultTextStyle(
              style: TextStyle(color: ink),
              child: const Center(
                child: LatexMathView(
                  source: r'\frac{x}{y}',
                  style: TextStyle(fontSize: 20),
                ),
              ),
            ),
          ),
        ),
      );
      final math = find.byType(LatexMathView);
      final rule = tester.widgetList<Container>(
        find.descendant(of: math, matching: find.byType(Container)),
      ).singleWhere((widget) => widget.constraints?.maxHeight == 1.1);
      expect(rule.color, ink);
      expect(tester.takeException(), isNull);
    });
  }
}
