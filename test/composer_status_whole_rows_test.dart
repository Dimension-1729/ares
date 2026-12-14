// 5.3.6: with the keyboard up, the status bar above the composer is capped
// to a share of the remaining height. A chip row that did not fit used to be
// cut in half by the composer field (Cache hit / Running chips clipped by the
// field border). Rows now drop out whole instead.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/context_status.dart';
import 'package:hermes_android/core/widgets/composer_context_status.dart';
import 'package:hermes_android/l10n/app_localizations.dart';

const _usage = UsageReading(
  contextUsed: 31000,
  contextMax: 100000,
  contextPercent: 31,
  cacheHitPct: 97,
);

final _layout = StatusBarLayout.defaults()
    .setVisible('cache-hit-rate', true)
    .setVisible('running-timer', true);

Widget _bar(double maxHeight, {double textScale = 1.0}) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 390,
          child: ComposerContextStatus(
            layout: _layout,
            usage: _usage,
            runningSinceMs: 1_700_000_000_000,
            nowMs: 1_700_000_719_000,
            compact: true,
            showMenu: false,
            maxHeight: maxHeight,
            onLayout: (_) {},
          ),
        ),
      ),
    ),
  ),
);

Rect _box(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('composer-context-status')));

RenderComposerWholeRows _rows(WidgetTester tester) =>
    tester.renderObject<RenderComposerWholeRows>(
      find.byKey(const ValueKey('composer-context-status')),
    );

/// Every chip that is painted lies entirely inside the status box.
void _expectNoChipCut(WidgetTester tester) {
  final box = _box(tester);
  final rows = _rows(tester);
  for (final element in find.byType(Chip).evaluate()) {
    final chip = element.renderObject! as RenderBox;
    final rect = chip.localToGlobal(Offset.zero) & chip.size;
    if (!rows.shows(chip)) continue;
    expect(
      rect.bottom,
      lessThanOrEqualTo(box.bottom + 0.01),
      reason: 'chip $rect is cut by the status box $box',
    );
  }
}

void main() {
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('x$scale: all rows show when there is room', (tester) async {
      await tester.pumpWidget(_bar(1000, textScale: scale));
      expect(_rows(tester).shownRows, 2);
      expect(find.text('Cache hit 97%'), findsOneWidget);
      for (final chip in find.byType(Chip).evaluate()) {
        expect(_rows(tester).shows(chip.renderObject!), isTrue);
      }
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.semantics.byLabel('Cache hit 97%'), findsOne);
      semantics.dispose();
      expect(find.textContaining('Running'), findsOneWidget);
      _expectNoChipCut(tester);
    });

    testWidgets('x$scale: one pixel short drops the chip row whole, never '
        'cutting a chip', (tester) async {
      await tester.pumpWidget(_bar(1000, textScale: scale));
      final full = _box(tester).height;
      final meter = tester
          .getSize(find.byKey(const ValueKey('composer-context-meter')))
          .height;
      expect(full, greaterThan(meter));

      await tester.pumpWidget(_bar(full - 1, textScale: scale));
      expect(tester.takeException(), isNull);
      expect(_rows(tester).shownRows, 1, reason: 'only the meter fits whole');
      final chips = find.byType(Chip).evaluate().toList();
      expect(chips, isNotEmpty);
      for (final chip in chips) {
        expect(_rows(tester).shows(chip.renderObject!), isFalse);
      }
      expect(_box(tester).height, moreOrLessEquals(meter, epsilon: 0.01));
      _expectNoChipCut(tester);
      // A dropped chip is neither hit-testable nor announced.
      expect(find.text('Cache hit 97%').hitTestable(), findsNothing);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.semantics.byLabel(RegExp('Context')), findsWidgets);
      expect(find.semantics.byLabel(RegExp('Cache hit')), findsNothing);
      expect(find.semantics.byLabel(RegExp('Running')), findsNothing);
      semantics.dispose();
    });

    testWidgets('x$scale: exactly enough room keeps every row', (tester) async {
      await tester.pumpWidget(_bar(1000, textScale: scale));
      final full = _box(tester).height;
      await tester.pumpWidget(_bar(full, textScale: scale));
      expect(_rows(tester).shownRows, 2);
      expect(find.text('Cache hit 97%').hitTestable(), findsOneWidget);
      _expectNoChipCut(tester);
    });

    testWidgets('x$scale: less room than the meter shows nothing rather than '
        'a cut meter', (tester) async {
      await tester.pumpWidget(_bar(1000, textScale: scale));
      final meter = tester
          .getSize(find.byKey(const ValueKey('composer-context-meter')))
          .height;
      await tester.pumpWidget(_bar(meter - 1, textScale: scale));
      expect(tester.takeException(), isNull);
      expect(_rows(tester).shownRows, 0);
      expect(_box(tester).height, 0.0);
    });
  }

  testWidgets('the chip row comes back when the keyboard closes', (
    tester,
  ) async {
    await tester.pumpWidget(_bar(1000));
    final full = _box(tester).height;
    await tester.pumpWidget(_bar(full - 1));
    expect(_rows(tester).shownRows, 1);
    await tester.pumpWidget(_bar(1000));
    expect(_rows(tester).shownRows, 2);
    expect(find.text('Cache hit 97%').hitTestable(), findsOneWidget);
  });
}
