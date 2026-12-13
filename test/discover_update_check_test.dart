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
import 'package:hermes_android/nextgen/data/discover/directory_clients.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/discover_update_capture.dart';

class _Fixture {
  _Fixture(
    this.prefs, {
    this.entries = 6,
    bool connected = true,
    String profile = 'fixture-profile',
  }) {
    admin = CapabilityAdmin(
      profile: profile,
      rest: (method, path, {query, body, timeout}) async {
        requests.add('$method $path');
        expect(query?['profile'], profile);
        expect(
          method,
          'GET',
          reason: 'Checking must never apply a skill update',
        );
        if (path == 'skills/hub/updates') {
          skillChecks++;
          return skillResponse();
        }
        if (path == 'skills') return const CapabilityResponse(200, '[]');
        if (path == 'skills/hub/official') {
          return CapabilityResponse(
            200,
            jsonEncode({
              'skills': List.generate(
                entries,
                (i) => {
                  'name': 'skill-$i',
                  'identifier': 'official/skill-$i',
                  'description': 'Fixture skill description',
                  'source': 'official',
                  'installed': true,
                },
              ),
            }),
          );
        }
        if (path == 'skills/hub/sources') {
          return const CapabilityResponse(200, '{"sources":[],"featured":[]}');
        }
        if (path == 'dashboard/plugins/catalog') {
          return CapabilityResponse(
            200,
            jsonEncode({
              'entries': List.generate(
                entries,
                (i) => {
                  'name': 'plugin-$i',
                  'title': 'Plugin $i',
                  'description': 'Fixture plugin description',
                  'tier': 'community',
                  'category': 'tools',
                  'repo': 'https://example.invalid/plugin-$i',
                  'sha': '1111111111111111111111111111111111111111',
                  'capabilities': {
                    'provides_tools': ['fixture_tool'],
                  },
                },
              ),
            }),
          );
        }
        throw StateError('Unexpected fixture endpoint $path');
      },
      rpc: (method, params) async {
        final action = params['action'];
        expect(params['profile'], profile);
        requests.add('$method $action');
        expect(method, 'plugins.manage');
        expect(
          ['list', 'check'],
          contains(action),
          reason: 'Checking must never apply a plugin update',
        );
        if (action == 'check') {
          pluginChecks++;
          return pluginResponse();
        }
        final hold = inventoryHold;
        if (hold != null) await hold.future;
        return {
          'plugins': List.generate(
            entries,
            (i) => {
              'name': 'plugin-$i',
              'key': 'plugin-$i',
              'description': 'Installed fixture plugin',
              'enabled': true,
              'status': 'enabled',
              'catalog_name': 'plugin-$i',
            },
          ),
        };
      },
    );
    directories = MockClient((request) async {
      publicRequests++;
      return http.Response(
        request.url.host == 'browse.sh' ? '{"skills":[]}' : '{"items":[]}',
        200,
      );
    });
    controller = _MeasuredController(
      admin: admin,
      owner: DiscoverOwnerSnapshot.fallback(
        profile: profile,
        gatewayIdentity: admin,
      ),
      prefs: prefs,
      connected: connected,
      directoryClient: directories,
    );
  }
  final SharedPreferences prefs;
  final int entries;
  final capture = GlobalKey();
  late final CapabilityAdmin admin;
  late final _MeasuredController controller;
  late final http.Client directories;
  final requests = <String>[];
  int skillChecks = 0;
  int pluginChecks = 0;
  int publicRequests = 0;
  Completer<void>? inventoryHold;
  Future<CapabilityResponse> Function() skillResponse = () async =>
      const CapabilityResponse(200, '{"updates":[]}');
  Future<Map<String, dynamic>> Function() pluginResponse = () async => {
    'check_results': <Object>[],
    'plugins': <Object>[],
  };
  Future<void> hydrate(DiscoverKindFilter kind) async {
    controller.setKindFilter(kind);
    await controller.loadInitialReal();
    controller.cards = 0;
  }

  void dispose() {
    controller.dispose();
    directories.close();
  }
}

class _MeasuredController extends DiscoverController {
  _MeasuredController({
    required super.admin,
    required super.owner,
    required super.prefs,
    required bool connected,
    required http.Client directoryClient,
  }) : super(
         isGatewayConnected: connected,
         clawHubClient: ClawHubClient(client: directoryClient),
         browseShClient: BrowseShClient(client: directoryClient),
         cacheDirectoryProvider: () async => null,
       );
  int cards = 0;
  @override
  bool isItemBusy(String keyId) {
    cards++;
    return super.isItemBusy(keyId);
  }

  @override
  Future<void> loadInitial() async {} // Render a hydrated controller without duplicate opening requests.
  Future<void> loadInitialReal() => super.loadInitial();
}

Widget _app(
  _Fixture fixture,
  DiscoverKindFilter kind, {
  double scale = 1,
  bool rtl = false,
}) => MaterialApp(
  locale: Locale(rtl ? 'ar' : 'en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
  builder: (context, child) => NgLocalizationScope(
    child: MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
  ),
  home: Scaffold(
    body: RepaintBoundary(
      key: fixture.capture,
      child: DiscoverCatalogueView(
        admin: fixture.admin,
        prefs: fixture.prefs,
        initialKindFilter: kind,
        controllerForTesting: fixture.controller,
      ),
    ),
  ),
);
Future<void> _mount(
  WidgetTester tester,
  _Fixture fixture,
  DiscoverKindFilter kind,
) async {
  await tester.runAsync(() => fixture.hydrate(kind));
  await tester.pumpWidget(_app(fixture, kind));
  await tester.pumpAndSettle();
}

Future<void> _tapCheck(WidgetTester tester) async {
  final button = find.byKey(const Key('discover-check-updates'));
  final scrollable = find
      .descendant(
        of: find.byKey(const Key('discover-list')),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(button, 200, scrollable: scrollable);
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pump();
}

void main() {
  setUpAll(loadDiscoverUpdateFonts);
  testWidgets('unknown plugin results do not claim everything is up to date', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final fixture = _Fixture(await SharedPreferences.getInstance());
    addTearDown(fixture.dispose);
    fixture.pluginResponse = () async => {
      'check_results': [
        {
          'name': 'plugin-0',
          'class': 'pip',
          'update_available': null,
          'reason': 'uncheckable',
        },
      ],
    };
    await _mount(tester, fixture, DiscoverKindFilter.plugins);
    await _tapCheck(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discover-updates-partial')), findsOneWidget);
    expect(find.byKey(const Key('discover-updates-empty')), findsNothing);
  });
  testWidgets(
    'server failure is inline, retryable and never exposes private error detail',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      fixture.skillResponse = () async => const CapabilityResponse(
        503,
        '{"detail":"Traceback at https://private.fixture.invalid/path?auth=fixture-value"}',
      );
      await _mount(tester, fixture, DiscoverKindFilter.skills);
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-error')), findsOneWidget);
      expect(find.textContaining('private.fixture.invalid'), findsNothing);
      expect(find.textContaining('Traceback'), findsNothing);
      expect(find.byKey(const Key('discover-updates-retry')), findsOneWidget);
      fixture.skillResponse = () async =>
          const CapabilityResponse(200, '{"updates":[]}');
      await tester.tap(find.byKey(const Key('discover-updates-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-empty')), findsOneWidget);
      expect(fixture.controller.checkingSkillUpdates, isFalse);
    },
  );
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenDiscoverNoticeAccepted.value = false;
  });
  tearDown(() => nextGenDiscoverNoticeAccepted.value = false);

  testWidgets(
    'malformed skill update envelope is a recoverable error not fake up-to-date',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      fixture.skillResponse = () async =>
          const CapabilityResponse(200, '{"updates":"wrong shape"}');
      await _mount(tester, fixture, DiscoverKindFilter.skills);
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-error')), findsOneWidget);
      expect(find.byKey(const Key('discover-updates-empty')), findsNothing);
      expect(fixture.controller.skillUpdatesChecked, isFalse);
      expect(fixture.controller.checkingSkillUpdates, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'plugin check stays single-flight while refreshing installed inventory',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await _mount(tester, fixture, DiscoverKindFilter.plugins);
      fixture.inventoryHold = Completer<void>();
      await _tapCheck(tester);
      await tester.pump();
      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('discover-check-updates')),
      );
      button.onPressed
          ?.call(); // Real stale/rapid second click must not start another check.
      await tester.pump();
      final observed = fixture.pluginChecks;
      fixture.inventoryHold!.complete();
      await tester.pumpAndSettle();
      expect(observed, 1);
      expect(fixture.controller.checkingPluginUpdates, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'captured check callback cannot issue a request after controller disposal',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      await _mount(tester, fixture, DiscoverKindFilter.skills);
      final callback = tester
          .widget<OutlinedButton>(
            find.byKey(const Key('discover-check-updates')),
          )
          .onPressed!;
      await tester.pumpWidget(const SizedBox());
      fixture.controller.dispose();
      callback();
      await tester.pump();
      fixture.directories.close();
      expect(fixture.skillChecks, 0);
      expect(tester.takeException(), isNull);
    },
  );

  for (final kind in [DiscoverKindFilter.skills, DiscoverKindFilter.plugins]) {
    for (final scenario in [
      '401',
      '403',
      '404',
      '405',
      '500',
      '504',
      'timeout',
      'disconnect',
      'missing',
      'null',
      'mixed',
      'bad-field',
      if (kind == DiscoverKindFilter.plugins) ...[
        'rpc-missing',
        'rpc-old-action',
        'rpc-denied',
      ],
    ]) {
      testWidgets(
        '${kind.name}: $scenario is safe and never a fake successful check',
        (tester) async {
          final fixture = _Fixture(await SharedPreferences.getInstance());
          addTearDown(fixture.dispose);
          await _mount(tester, fixture, kind);
          final status = int.tryParse(scenario);
          fixture.skillResponse = () async {
            if (status != null) {
              return CapabilityResponse(
                status,
                status == 404
                    ? '{"detail":"Not Found"}'
                    : '{"detail":"private response detail"}',
              );
            }
            if (scenario == 'timeout') {
              throw TimeoutException('https://private.fixture.invalid/timeout');
            }
            if (scenario == 'disconnect') {
              throw const SocketException('private.fixture.invalid');
            }
            return CapabilityResponse(200, switch (scenario) {
              'missing' => '{"error":"wrong envelope"}',
              'null' => 'null',
              'mixed' => '{"updates":[{"name":"valid"},17]}',
              _ => '{"updates":[{"name":"valid","source":{}}]}',
            });
          };
          fixture.pluginResponse = () async {
            if (scenario.startsWith('rpc-')) {
              throw CapabilityException(
                'private response detail',
                rpcCode: switch (scenario) {
                  'rpc-missing' => -32601,
                  'rpc-old-action' => 4017,
                  _ => -32003,
                },
              );
            }
            if (status != null) {
              throw CapabilityException(
                'private response detail',
                statusCode: status,
              );
            }
            if (scenario == 'timeout') {
              throw TimeoutException('https://private.fixture.invalid/timeout');
            }
            if (scenario == 'disconnect') {
              throw const SocketException('private.fixture.invalid');
            }
            return switch (scenario) {
              'missing' => {'error': 'wrong envelope'},
              'null' => {'check_results': null},
              'mixed' => {
                'check_results': [
                  {'name': 'valid'},
                  17,
                ],
              },
              _ => {
                'check_results': [
                  {'name': 'valid', 'update_available': 'true'},
                ],
              },
            };
          };
          await _tapCheck(tester);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('discover-updates-error')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('discover-updates-empty')), findsNothing);
          expect(fixture.controller.checkingSkillUpdates, isFalse);
          expect(fixture.controller.checkingPluginUpdates, isFalse);
          expect(
            kind == DiscoverKindFilter.skills
                ? fixture.controller.skillUpdatesChecked
                : fixture.controller.pluginUpdatesChecked,
            isFalse,
          );
          expect(find.textContaining('private.fixture.invalid'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'older bare skill lists remain supported and mixed plugin results stay truthful',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      fixture.skillResponse = () async => const CapabilityResponse(
        200,
        '[{"name":"skill-0","identifier":"official/skill-0"}]',
      );
      await _mount(tester, fixture, DiscoverKindFilter.skills);
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discover-updates-available')),
        findsOneWidget,
      );
      expect(fixture.controller.skillUpdates.single.name, 'skill-0');
      fixture.controller.setKindFilter(DiscoverKindFilter.plugins);
      fixture.pluginResponse = () async => {
        'check_results': [
          {
            'name': 'plugin-0',
            'class': 'git',
            'update_available': true,
            'current': 'a',
            'latest': 'b',
          },
          {'name': 'plugin-1', 'class': 'pip', 'update_available': null},
          {'name': 'plugin-2', 'class': 'local', 'update_available': false},
        ],
      };
      await tester.pump();
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-partial')), findsOneWidget);
      expect(
        find.byKey(const Key('discover-updates-available')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('discover-updates-empty')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'legacy plugin inventory responses preserve explicit availability without inventing it',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await _mount(tester, fixture, DiscoverKindFilter.plugins);
      fixture.pluginResponse = () async => {
        'plugins': [
          {'name': 'plugin-0', 'update_available': true},
        ],
      };
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discover-updates-available')),
        findsOneWidget,
      );
      fixture.pluginResponse = () async => {
        'plugins': [
          {'name': 'plugin-0'},
        ],
      };
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-partial')), findsOneWidget);
      expect(find.byKey(const Key('discover-updates-empty')), findsNothing);
    },
  );

  testWidgets(
    'late owner replies cannot replace a new profile check or clear its busy state',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      final first = _Fixture(prefs);
      final second = _Fixture(prefs, profile: 'replacement-profile');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await _mount(tester, first, DiscoverKindFilter.skills);
      final old = Completer<CapabilityResponse>();
      first.skillResponse = () => old.future;
      await _tapCheck(tester);
      final current = Completer<CapabilityResponse>();
      second.skillResponse = () => current.future;
      first.controller.updateBinding(
        admin: second.admin,
        nextOwner: second.controller.owner,
      );
      await first.controller.loadInitialReal();
      final newCheck = first.controller.checkSkillUpdates();
      old.complete(
        const CapabilityResponse(
          200,
          '{"updates":[{"name":"old-owner","identifier":"old"}]}',
        ),
      );
      await tester.pump();
      expect(first.controller.checkingSkillUpdates, isTrue);
      expect(first.controller.skillUpdates, isEmpty);
      current.complete(
        const CapabilityResponse(
          200,
          '{"updates":[{"name":"new-owner","identifier":"new"}]}',
        ),
      );
      await newCheck;
      await tester.pumpAndSettle();
      expect(first.controller.skillUpdates.single.name, 'new-owner');
      expect(first.controller.checkingSkillUpdates, isFalse);
      expect(find.textContaining('old-owner'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disconnection fences a captured check callback', (tester) async {
    final fixture = _Fixture(await SharedPreferences.getInstance());
    addTearDown(fixture.dispose);
    await _mount(tester, fixture, DiscoverKindFilter.skills);
    final callback = tester
        .widget<OutlinedButton>(find.byKey(const Key('discover-check-updates')))
        .onPressed!;
    fixture.controller.updateBinding(
      admin: fixture.admin,
      nextOwner: fixture.controller.owner,
      isGatewayConnected: false,
    );
    callback();
    await tester.pump(const Duration(milliseconds: 200));
    expect(fixture.skillChecks, 0);
    expect(fixture.controller.checkingSkillUpdates, isFalse);
  });

  for (final consent in [false, true]) {
    testWidgets(
      'update check makes no new public requests consent=$consent and tolerates revoke/pop',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        await NextGenPreferences.setDiscoverNoticeAccepted(prefs, consent);
        final fixture = _Fixture(prefs);
        addTearDown(fixture.dispose);
        await _mount(tester, fixture, DiscoverKindFilter.all);
        final publicBefore = fixture.publicRequests;
        final pending = Completer<CapabilityResponse>();
        fixture.skillResponse = () => pending.future;
        await _tapCheck(tester);
        await fixture.controller.revokeNotice();
        await tester.pumpWidget(const SizedBox());
        pending.complete(const CapabilityResponse(200, '{"updates":[]}'));
        await tester.pump();
        expect(fixture.publicRequests, publicBefore);
        if (!consent) expect(publicBefore, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'pending failure retry and success paint without losing filters or search draft',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await _mount(tester, fixture, DiscoverKindFilter.plugins);
      fixture.controller.setFilter(DiscoverFilterMode.installed);
      await tester.enterText(
        find.byKey(const Key('discover-search-input')),
        'plugin',
      );
      await tester.pumpAndSettle();
      final pending = Completer<Map<String, dynamic>>();
      fixture.pluginResponse = () => pending.future;
      await _tapCheck(tester);
      await tester.ensureVisible(
        find.byKey(const Key('discover-updates-loading')),
      );
      await captureDiscoverUpdate(tester, fixture.capture, 'pending');
      pending.completeError(
        const CapabilityException('private failure detail', statusCode: 503),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-error')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('discover-updates-error')),
      );
      await captureDiscoverUpdate(tester, fixture.capture, 'failure-retry');
      fixture.pluginResponse = () async => {
        'check_results': [
          {'name': 'plugin-0', 'update_available': true},
        ],
      };
      await tester.tap(find.byKey(const Key('discover-updates-retry')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('discover-updates-available')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('discover-updates-available')),
      );
      await captureDiscoverUpdate(tester, fixture.capture, 'retry-success');
      expect(fixture.controller.filter, DiscoverFilterMode.installed);
      expect(fixture.controller.query, 'plugin');
      final scrollable = find
          .descendant(
            of: find.byKey(const Key('discover-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('discover-search-input')))
            .controller!
            .text,
        'plugin',
      );
      fixture.pluginResponse = () async => {'check_results': <Object>[]};
      await _tapCheck(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('discover-updates-empty')), findsOneWidget);
      await captureDiscoverUpdate(tester, fixture.capture, 'zero-updates');
    },
  );

  testWidgets('narrow RTL large text update errors remain usable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final fixture = _Fixture(await SharedPreferences.getInstance());
    addTearDown(fixture.dispose);
    await fixture.hydrate(DiscoverKindFilter.plugins);
    fixture.pluginResponse = () async =>
        throw const CapabilityException('failure', rpcCode: 4003);
    await tester.pumpWidget(
      _app(fixture, DiscoverKindFilter.plugins, scale: 2, rtl: true),
    );
    await tester.pumpAndSettle();
    await _tapCheck(tester);
    await tester.pumpAndSettle();
    final error = find.byKey(const Key('discover-updates-error'));
    await tester.scrollUntilVisible(
      error,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('discover-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(error, findsOneWidget);
    expect(Directionality.of(tester.element(error)), TextDirection.rtl);
    expect(tester.takeException(), isNull);
    await captureDiscoverUpdate(
      tester,
      fixture.capture,
      'rtl-320-text2-failure',
    );
  });

  testWidgets('owned view disposal also fences its captured toolbar callback', (
    tester,
  ) async {
    final fixture = _Fixture(await SharedPreferences.getInstance());
    addTearDown(fixture.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: DiscoverCatalogueView(
            admin: fixture.admin,
            prefs: fixture.prefs,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final oldTap = tester
        .widget<OutlinedButton>(find.byKey(const Key('discover-check-updates')))
        .onPressed!;
    await tester.pumpWidget(const SizedBox());
    oldTap();
    await tester.pump();
    expect(fixture.skillChecks, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unexpected programmer errors are reported without private detail and release busy state',
    (tester) async {
      final fixture = _Fixture(await SharedPreferences.getInstance());
      addTearDown(fixture.dispose);
      await _mount(tester, fixture, DiscoverKindFilter.skills);
      fixture.skillResponse = () async =>
          throw StateError('private-credential-value');
      await _tapCheck(tester);
      final reported = tester.takeException();
      expect(reported, isA<StateError>());
      expect('$reported', contains('Unexpected Discover update check failure'));
      expect('$reported', isNot(contains('private-credential-value')));
      await tester.pumpAndSettle();
      expect(fixture.controller.checkingSkillUpdates, isFalse);
      expect(find.byKey(const Key('discover-updates-error')), findsOneWidget);
    },
  );

  test('update-check copy is translated in all 14 ARBs', () {
    final files = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.arb'))
        .toList();
    expect(files, hasLength(15));
    final english =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
    for (final file in files) {
      final data = jsonDecode(file.readAsStringSync()) as Map;
      for (final key in [
        'ng_discover_update_check_unavailable',
        'ng_discover_update_check_partial',
      ]) {
        expect(data[key], isA<String>());
        expect((data[key] as String).trim(), isNotEmpty);
        if (!file.path.endsWith('app_en.arb')) {
          expect(data[key], isNot(english[key]));
        }
      }
    }
  });

  for (final kind in DiscoverKindFilter.values) {
    testWidgets(
      'actual ${kind.name} toolbar checks are read-only and keep cards lazy',
      (tester) async {
        final fixture = _Fixture(
          await SharedPreferences.getInstance(),
          entries: 2000,
        );
        addTearDown(fixture.dispose);
        await _mount(tester, fixture, kind);
        fixture.controller.cards = 0;
        final skillHold = Completer<CapabilityResponse>();
        final pluginHold = Completer<Map<String, dynamic>>();
        fixture.skillResponse = () => skillHold.future;
        fixture.pluginResponse = () => pluginHold.future;
        await _tapCheck(tester);
        expect(
          find.byKey(const Key('discover-updates-loading')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('discover-check-updates')),
              )
              .onPressed,
          isNull,
        );
        final cards = fixture.controller.cards;
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump(const Duration(milliseconds: 450));
        expect(
          fixture.controller.cards,
          cards,
          reason: 'Loading animation cannot rebuild the catalogue',
        );
        expect(cards, lessThan(30));
        final checksFinished = Completer<void>();
        void observeFinished() {
          if (!fixture.controller.checkingSkillUpdates &&
              !fixture.controller.checkingPluginUpdates &&
              !checksFinished.isCompleted) {
            checksFinished.complete();
          }
        }

        fixture.controller.addListener(observeFinished);
        addTearDown(() => fixture.controller.removeListener(observeFinished));
        skillHold.complete(
          CapabilityResponse(
            200,
            jsonEncode({
              'updates': List.generate(
                2000,
                (i) => {
                  'name': 'skill-$i',
                  'identifier': 'official/skill-$i',
                  'source': 'official',
                },
              ),
            }),
          ),
        );
        pluginHold.complete({
          'check_results': List.generate(
            2000,
            (i) => {
              'name': 'plugin-$i',
              'class': 'git',
              'update_available': true,
            },
          ),
        });
        await tester.runAsync(
          () => checksFinished.future.timeout(const Duration(seconds: 10)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('discover-updates-available')),
          findsOneWidget,
        );
        expect(fixture.controller.cards, lessThan(60));
        expect(
          kind == DiscoverKindFilter.skills || kind == DiscoverKindFilter.all
              ? fixture.controller.skillUpdates.length
              : fixture.controller.pluginCheckRows.length,
          2000,
        );
        expect(
          fixture.requests.any(
            (request) =>
                request.contains('update_all') || request.startsWith('POST'),
          ),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
