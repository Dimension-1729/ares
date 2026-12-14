import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/discover_artwork.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

Widget host(Widget child) => MaterialApp(
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  setUp(() {
    final original = nextGenDiscoverNoticeAccepted.value;
    nextGenDiscoverNoticeAccepted.value = true;
    addTearDown(() => nextGenDiscoverNoticeAccepted.value = original);
  });

  testWidgets(
    'open screenshot lightbox drops remote media after consent revoke',
    (tester) async {
      await tester.pumpWidget(
        host(
          const DiscoverScreenshotsStrip(
            title: 'Fixture screenshots',
            screenshots: ['https://example.invalid/fixture.png'],
            allowNetworkImages: true,
          ),
        ),
      );
      await tester.tap(find.byType(DiscoverArtwork));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      nextGenDiscoverNoticeAccepted.value = false;
      await tester.pump();
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(find.byType(Dialog), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.byType(Image)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('stale screenshot gesture cannot reopen media after revoke', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const DiscoverScreenshotsStrip(
          title: 'Fixture screenshots',
          screenshots: ['https://example.invalid/fixture.png'],
          allowNetworkImages: true,
        ),
      ),
    );
    nextGenDiscoverNoticeAccepted.value = false;
    await tester.tap(find.byType(DiscoverArtwork));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('stale video launch callback rechecks current consent', (
    tester,
  ) async {
    var launches = 0;
    await tester.pumpWidget(
      host(
        DiscoverDemoVideoSection(
          videoUrls: const ['https://example.invalid/fixture.mp4'],
          allowNetworkMedia: true,
          debugInlineVideoSupported: false,
          onLaunchUrl: (_) async {
            launches++;
            return true;
          },
        ),
      ),
    );
    final button = find.byKey(const ValueKey('discover-play-demo'));
    final callback = tester.widget<FilledButton>(button).onPressed!;
    callback();
    await tester.pump();
    expect(launches, 1, reason: 'consented external launch still works');
    nextGenDiscoverNoticeAccepted.value = false;
    callback();
    await tester.pump();
    expect(launches, 1, reason: 'old gesture must not bypass revoked consent');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
