// The in-app sign-in page: what it does with the addresses its web view
// reports. The web view itself is replaced (tests have none).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/ui/sign_in_web_page.dart';

final _authorize = Uri.parse(
  'https://hermes.example.com/auth/native/authorize?state=s1',
);
const _callback = 'http://127.0.0.1:43123/callback?code=c1&state=s1';

bool _isCallback(Uri uri) =>
    uri.host == '127.0.0.1' && uri.port == 43123 && uri.path == '/callback';

/// The page's loading bar never rests, so a settle would never return.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  late NgSignInWebEvents events;
  Object? outcome;

  Future<void> open(WidgetTester tester, {Locale? locale}) async {
    outcome = null;
    // A fresh app each time: an earlier page may still be open.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => NgLocalizationScope(child: child!),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              outcome = await Navigator.of(context).push<SignInPageOutcome>(
                MaterialPageRoute(
                  builder: (_) => NgSignInWebPage(
                    authorize: _authorize,
                    isCallback: _isCallback,
                    debugView: (e) {
                      events = e;
                      return const Placeholder();
                    },
                  ),
                ),
              );
              outcome ??= 'popped without a result';
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  String host(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('ng-sign-in-web-host'))).data!;

  testWidgets('follows the sign-in and closes on the callback', (tester) async {
    await open(tester);
    expect(host(tester), 'hermes.example.com');

    // Off to the identity provider, through its one-time-code step.
    expect(events.visit('https://auth.example.com/if/flow/login/'), isFalse);
    expect(events.visit('https://auth.example.com/if/flow/otp/'), isFalse);
    await tester.pump();
    expect(host(tester), 'auth.example.com');
    expect(outcome, isNull);

    // Back through the gateway to the app's own address: not to be loaded.
    expect(
      events.visit('https://hermes.example.com/auth/callback?code=x&state=y'),
      isFalse,
    );
    expect(events.visit(_callback), isTrue);
    await settle(tester);
    expect(
      outcome,
      isA<SignInPageCallback>().having((o) => o.uri.queryParameters, 'query', {
        'code': 'c1',
        'state': 's1',
      }),
    );
    expect(find.byType(NgSignInWebPage), findsNothing);

    // A second report of the same address (page start, then the load error)
    // finds the page gone and does nothing.
    expect(events.visit(_callback), isTrue);
    events.failed('net::ERR_CLEARTEXT_NOT_PERMITTED');
    await settle(tester);
  });

  testWidgets('close, system back and the browser button each say so', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('ng-sign-in-web-close')));
    await settle(tester);
    expect(outcome, isA<SignInPageClosed>());

    await open(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(outcome, isA<SignInPageClosed>());

    await open(tester);
    await tester.tap(find.byKey(const Key('ng-sign-in-web-use-browser')));
    await settle(tester);
    expect(outcome, isA<SignInPageUseBrowser>());
  });

  testWidgets('a page that will not load can be tried again', (tester) async {
    await open(tester);
    events.failed('net::ERR_NAME_NOT_RESOLVED');
    await tester.pump();
    expect(find.text('net::ERR_NAME_NOT_RESOLVED'), findsOneWidget);
    expect(find.byType(Placeholder), findsNothing);

    await tester.tap(find.byKey(const Key('ng-sign-in-web-retry')));
    await tester.pump();
    expect(find.text('net::ERR_NAME_NOT_RESOLVED'), findsNothing);
    expect(find.byType(Placeholder), findsOneWidget);
    expect(outcome, isNull);
  });

  testWidgets('the browser button is labelled in every language', (
    tester,
  ) async {
    final english = lookupAppLocalizations(
      const Locale('en'),
    ).ng_sign_in_use_default_browser;
    expect(english, 'Use your default browser instead');
    for (final locale in AppLocalizations.supportedLocales) {
      if (locale.languageCode == 'en') continue;
      final label = lookupAppLocalizations(
        locale,
      ).ng_sign_in_use_default_browser;
      expect(label, isNot(english), reason: '$locale');
      expect(label.trim(), isNotEmpty, reason: '$locale');
    }

    await open(tester, locale: const Locale('de'));
    expect(
      find.byTooltip('Stattdessen den Standardbrowser verwenden'),
      findsOneWidget,
    );
    // `ngL` is a global: leave it in English for the next test file.
    await open(tester, locale: const Locale('en'));
    expect(find.byTooltip(english), findsOneWidget);
  });

  test('only a phone shows the sign-in inside the app', () {
    // Under test there is no web view at all.
    expect(NgSignInWebPage.supported, isFalse);
    NgSignInWebPage.debugSupported = true;
    addTearDown(() => NgSignInWebPage.debugSupported = null);
    expect(NgSignInWebPage.supported, isTrue);
  });
}
