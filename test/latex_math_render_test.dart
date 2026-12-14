import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _mountReply(WidgetTester tester, String content) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final connection = SavedConnection(
    id: 'math-fixture',
    label: 'Math',
    host: '127.0.0.1',
    port: 9,
    apiKey: '',
    desktopGatewayUrl: 'http://127.0.0.1:9',
    singleLogin: true,
    signInMethod: 'none',
  );
  final gateway = NextGenGateway(connection);
  final chat = NgChatController(gateway, sessionId: 'stored');
  chat.debugApplyHistory([
    {'role': 'assistant', 'id': 'm1', 'content': content},
  ]);
  addTearDown(() {
    chat.dispose();
    gateway.dispose();
  });

  await tester.binding.setSurfaceSize(const Size(420, 720));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      home: NgScope(
        connManager: ConnectionManager(prefs),
        gateway: gateway,
        connections: [connection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: NgChatView(chat: chat),
      ),
    ),
  );
  await tester.pump();
}

List<String> _renderedStrings(WidgetTester tester) {
  final out = <String>[];
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    out.add(rich.text.toPlainText());
  }
  for (final text in tester.widgetList<Text>(find.byType(Text))) {
    if (text.data != null) out.add(text.data!);
  }
  return out;
}

void main() {
  testWidgets(
    'renders inline and display LaTeX math while preserving currency and code',
    (tester) async {
      await _mountReply(
        tester,
        r'''
The ridge solution is $\hat{\theta}=(A^{H}A+\lambda I)^{-1}A^{H}y$ with $\lambda=10^{-3}$.

$$
\frac{-b \pm \sqrt{b^2 - 4ac}}{2a}
$$

Cost is $50 and $100, or $50-$100.

Inline code `$x^2$` stays raw.

```tex
$$\alpha + \beta$$
```
''',
      );

      final allText = _renderedStrings(tester).join('\n');

      // Inline and display math are typeset, not left as raw $...$ / \frac.
      expect(allText, isNot(contains(r'$\hat{\theta}')));
      expect(allText, isNot(contains(r'\lambda')));
      expect(allText, isNot(contains(r'\frac{')));
      expect(allText, contains('θ'));
      expect(allText, contains('λ'));
      expect(allText, contains('±'));

      // Display fraction places numerator strictly above denominator.
      final numFinder = find.text('−b ± ', findRichText: true);
      final denFinder = find.text('2a', findRichText: true);
      if (numFinder.evaluate().isNotEmpty && denFinder.evaluate().isNotEmpty) {
        expect(
          tester.getTopLeft(numFinder.first).dy,
          lessThan(tester.getTopLeft(denFinder.first).dy),
        );
      }

      // Currency and code stay literal.
      expect(allText, contains(r'$50 and $100'));
      expect(allText, contains(r'$50-$100'));
      expect(allText, contains(r'$x^2$'));
      expect(allText, contains(r'$$\alpha + \beta$$'));

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('falls back gracefully on unclosed or unsupported TeX syntax', (
    tester,
  ) async {
    await _mountReply(
      tester,
      r'Bad inline $\customunknownmacro{1}{2}$ and unclosed $x + y and \begin{matrix}1 & 2 \\ 3 & 4\end{matrix}',
    );
    expect(tester.takeException(), isNull);
    final allText = _renderedStrings(tester).join('\n');
    expect(allText, contains(r'$x + y'));
    await tester.pumpWidget(const SizedBox());
  });
}
