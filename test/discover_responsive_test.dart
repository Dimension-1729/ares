import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';

import 'support/discover_responsive_capture.dart';

class _MeasuredController extends DiscoverController {
  _MeasuredController(CapabilityAdmin admin, SharedPreferences prefs)
    : super(
        admin: admin,
        owner: DiscoverOwnerSnapshot.fallback(
          profile: 'default',
          gatewayIdentity: admin,
        ),
        initialKindFilter: DiscoverKindFilter.plugins,
        prefs: prefs,
      );
  int cards = 0;
  void rebuildCatalogue() => notifyListeners();
  @override
  bool isItemBusy(String keyId) {
    cards++;
    return super.isItemBusy(keyId);
  }

  @override
  Future<void> loadInitial() async {} // Already hydrated, as on a warm reopen.
}

void main() {
  setUpAll(loadResponsiveCaptureFonts);
  testWidgets('large warm catalogue constructs only viewport cards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'entries': List.generate(
        2000,
        (i) => {
          'name': 'fixture-$i',
          'title': 'Fixture plugin $i',
          'description':
              'Synthetic catalogue entry for responsive route profiling.',
          'tier': 'community',
          'category': 'tools',
          'repo': 'https://example.invalid/plugin-$i',
          'sha': '1111111111111111111111111111111111111111',
          'capabilities': {
            'provides_tools': ['fixture_tool_$i'],
          },
        },
      ),
    });
    final admin = CapabilityAdmin(
      profile: 'default',
      rest: (method, path, {query, body, timeout}) async => CapabilityResponse(
        200,
        path == 'dashboard/plugins/catalog' ? payload : '[]',
      ),
    );
    final controller = _MeasuredController(admin, prefs);
    final hydration = Stopwatch()..start();
    await tester.runAsync(controller.loadPlugins);
    hydration.stop();
    debugPrint(
      'RESPONSIVE cold fixture hydrate/parse: ${hydration.elapsedMicroseconds}us',
    );
    expect(controller.buildPluginItems().length, 2000);
    // Warm the app shell before timing route content (exclude first-ever
    // MaterialApp/font/localisation bootstrap from this opening observation).
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SizedBox()),
      ),
    );
    await tester.pumpAndSettle();
    final key = GlobalKey();
    final watch = Stopwatch()..start();
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: DiscoverCatalogueView(
              admin: admin,
              prefs: prefs,
              initialKindFilter: DiscoverKindFilter.plugins,
              controllerForTesting: controller,
            ),
          ),
        ),
      ),
    );
    watch.stop();
    final openingCards = controller.cards;
    debugPrint(
      'RESPONSIVE warm first pump: ${watch.elapsedMicroseconds}us; card constructors: ${controller.cards}/2000',
    );
    final stage = Platform.environment['DISCOVER_CAPTURE_STAGE'];
    if (stage != null) {
      await captureResponsiveWidget(tester, key, '$stage-discover');
    }
    await tester.pump();
    controller.cards = 0;
    final refresh = Stopwatch()..start();
    controller.rebuildCatalogue();
    await tester.pump();
    refresh.stop();
    debugPrint(
      'RESPONSIVE warm rebuild: ${refresh.elapsedMicroseconds}us; card constructors: ${controller.cards}/2000',
    );
    expect(
      openingCards,
      lessThan(25),
      reason: 'Offscreen cards must not be eagerly composed on route opening.',
    );
    expect(controller.cards, lessThan(25));
    // No truncation: search includes the final catalogue entry without forcing
    // the test runner to lay out thousands of variable-height cards.
    controller.setQuery('fixture-1999');
    await tester.pump();
    expect(
      find.byKey(const Key('discover-plugin-card-fixture-1999')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  for (final consent in [false, true]) {
    testWidgets(
      'cold route stays interactive with held requests consent=$consent',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          NextGenPreferences.discoverNoticeAcceptedKey: consent,
        });
        nextGenDiscoverNoticeAccepted.value = consent;
        final prefs = await SharedPreferences.getInstance();
        final held = Completer<CapabilityResponse>();
        final capture = GlobalKey();
        final heldDirectory = Completer<http.Response>();
        var publicRequests = 0;
        final directoryClient = MockClient((request) async {
          publicRequests++;
          expect(request.headers.keys, isNot(contains('authorization')));
          if (request.url.host == 'browse.sh') return heldDirectory.future;
          return http.Response('{"items":[]}', 200);
        });
        addTearDown(directoryClient.close);
        final admin = CapabilityAdmin(
          profile: 'default',
          rest: (method, path, {query, body, timeout}) async {
            if (path == 'skills') return held.future;
            if (path == 'skills/hub/official') {
              return const CapabilityResponse(
                200,
                '{"skills":[{"name":"available-now","identifier":"official/available-now","description":"Available before inventory finishes","source":"official"}]}',
              );
            }
            if (path == 'skills/hub/sources') {
              return const CapabilityResponse(
                200,
                '{"sources":[],"featured":[]}',
              );
            }
            return const CapabilityResponse(200, '{}');
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(),
                        body: RepaintBoundary(
                          key: capture,
                          child: DiscoverCatalogueView(
                            admin: admin,
                            prefs: prefs,
                            clawHubClient: ClawHubClient(
                              client: directoryClient,
                            ),
                            browseShClient: BrowseShClient(
                              client: directoryClient,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Open fixture Discover'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open fixture Discover'));
        await tester.pump();
        expect(find.byKey(const Key('discover-empty')), findsNothing);
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byKey(const Key('discover-loading')), findsOneWidget);
        expect(
          find.byKey(const Key('discover-skill-card-official/available-now')),
          findsOneWidget,
        );
        await captureResponsiveWidget(
          tester,
          capture,
          'discover-held-inventory-consent-$consent',
        );
        final input = find.byType(TextField).first;
        await tester.enterText(input, 'available');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('available'), findsOneWidget);
        expect(held.isCompleted, isFalse);
        held.complete(const CapabilityResponse(503, '{}'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(publicRequests, consent ? greaterThan(0) : 0);
        expect(heldDirectory.isCompleted, isFalse);
        await tester.tap(find.byType(BackButton));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Open fixture Discover'), findsOneWidget);
        heldDirectory.complete(http.Response('{}', 503));
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        nextGenDiscoverNoticeAccepted.value = false;
        expect(tester.takeException(), isNull);
      },
    );
  }
}
