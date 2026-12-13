import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/capabilities/capability_admin.dart';
import 'package:hermes_android/core/capabilities/discover_controller.dart';
import 'package:hermes_android/core/capabilities/discover_install_registry.dart';
import 'package:hermes_android/core/capabilities/discover_models.dart';
import 'package:hermes_android/core/capabilities/discover_view.dart';
import 'package:hermes_android/core/models/connection.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'support/discover_responsive_capture.dart';

const _sha = '1111111111111111111111111111111111111111';

class _Rig {
  _Rig(this.prefs, {this.update = false}) {
    installed = update;
    owner = DiscoverOwnerSnapshot.fromConnection(
      SavedConnection(
        id: 'operation-${identity.hashCode}',
        label: 'Fixture gateway',
        host: 'fixture.invalid',
        port: 8642,
        apiKey: 'fixture-only-key',
        gatewayProfile: 'work',
      ),
      gatewayIdentity: identity,
    );
    entry = {
      'name': 'fixture',
      'title': 'Fixture plugin',
      'description': 'Fixture action',
      'repo': 'https://example.invalid/fixture',
      'sha': _sha,
      'version': '2.0',
      'tier': 'official',
      'category': 'tools',
      'capabilities': {
        'provides_tools': ['fixture_run'],
        'requires_env': ['PLUGIN_KEY'],
      },
    };
    admin = CapabilityAdmin(
      profile: 'work',
      rest: (method, path, {query, body, timeout}) async {
        reads.add('$method $path');
        if (path == 'dashboard/plugins/catalog') {
          return CapabilityResponse(
            200,
            jsonEncode({
              'entries': [entry],
            }),
          );
        }
        if (path == 'skills/hub/official') {
          return const CapabilityResponse(200, '{"skills":[]}');
        }
        if (path == 'skills/hub/sources') {
          return const CapabilityResponse(200, '{"sources":[],"featured":[]}');
        }
        return const CapabilityResponse(200, '[]');
      },
      rpc: (method, params) async {
        if (method == 'plugins.catalog.lookup') {
          return {'status': 'found', 'entry': entry};
        }
        if (params['action'] == 'list') {
          reads.add('plugins.manage/list');
          if (inventoryGate != null) return inventoryGate!.future;
          return {
            'plugins': [
              if (installed)
                {
                  'name': 'fixture',
                  'key': 'fixture',
                  'catalog_name': 'fixture',
                  'version': version,
                  'status': enabled ? 'enabled' : 'disabled',
                  'enabled': enabled,
                  'installed_sha': version == '2.0' ? _sha : '2' * 40,
                  'update_available': update && version != '2.0',
                  if (!enabled)
                    'settings_schema': [
                      {
                        'key': 'PLUGIN_KEY',
                        'label': 'PLUGIN_KEY',
                        'required': true,
                        'type': 'secret',
                        'has_value': false,
                      },
                    ],
                },
            ],
          };
        }
        if (params['action'] == 'install' || params['action'] == 'update') {
          writes.add(Map.of(params));
          if (!dispatched.isCompleted) dispatched.complete();
          return mutation.future;
        }
        throw StateError('Unexpected fixture RPC $method ${params['action']}');
      },
    );
  }
  final SharedPreferences prefs;
  final bool update;
  final identity = Object();
  GlobalKey capture = GlobalKey();
  late final DiscoverOwnerSnapshot owner;
  late final CapabilityAdmin admin;
  late final Map<String, Object> entry;
  final mutation = Completer<Map<String, dynamic>>();
  final dispatched = Completer<void>();
  final writes = <Map<String, dynamic>>[];
  final reads = <String>[];
  Completer<Map<String, dynamic>>? inventoryGate;
  late bool installed;
  bool enabled = true;
  String version = '1.0';

  DiscoverController controller() => DiscoverController(
    admin: admin,
    owner: owner,
    prefs: prefs,
    initialKindFilter: DiscoverKindFilter.plugins,
    cacheMetadata: true,
    cacheDirectoryProvider: () async => null,
  );

  Widget app({Locale locale = const Locale('en'), double scale = 1}) =>
      MaterialApp(
        locale: locale,
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance).copyWith(
          textTheme: nextGenTheme(
            Brightness.dark,
            NextGenLook.instance,
          ).textTheme.apply(fontFamilyFallback: const ['AresCaptureArabic']),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const Key('open-operation-discover'),
              onPressed: () {
                final routeCapture = GlobalKey();
                capture = routeCapture;
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RepaintBoundary(
                      key: routeCapture,
                      child: DiscoverCatalogueScreen(
                        admin: admin,
                        owner: owner,
                        prefs: prefs,
                        initialKindFilter: DiscoverKindFilter.plugins,
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open fixture Discover'),
            ),
          ),
        ),
      );
}

Future<void> _until(WidgetTester tester, bool Function() condition) async {
  for (var frame = 0; frame < 80; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (condition()) return;
  }
  fail('Expected semantic operation condition did not arrive');
}

Future<void> _catalogueVisible(WidgetTester tester, Finder target) async {
  final scrollable = find
      .descendant(
        of: find.byKey(const Key('discover-list')),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: scrollable,
    maxScrolls: 30,
  );
  await tester.pump();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open-operation-discover')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await _catalogueVisible(
    tester,
    find.byKey(const Key('discover-plugin-card-fixture')),
  );
}

Future<void> _begin(
  WidgetTester tester,
  _Rig rig, {
  bool detail = false,
}) async {
  final verb = rig.update ? 'update' : 'install';
  final button = find.byKey(Key('discover-plugin-$verb-fixture'));
  await _catalogueVisible(tester, button);
  if (detail) {
    final details = find.byKey(const Key('discover-plugin-details-fixture'));
    await tester.ensureVisible(details);
    await tester.tap(details);
    await _until(
      tester,
      () => find.byKey(Key('discover-detail-$verb')).evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.ensureVisible(find.byKey(Key('discover-detail-$verb')));
    await tester.pump();
    await tester.tap(find.byKey(Key('discover-detail-$verb')));
  } else {
    await tester.tap(button);
  }
  await _until(
    tester,
    () => find.byKey(Key('discover-confirm-$verb')).evaluate().isNotEmpty,
  );
}

Future<void> _confirm(WidgetTester tester, _Rig rig) async {
  final key = Key(
    rig.update ? 'discover-confirm-update' : 'discover-confirm-install',
  );
  await tester.ensureVisible(find.byKey(key));
  await tester.tap(find.byKey(key));
  await _until(tester, () => rig.dispatched.isCompleted);
}

void main() {
  setUpAll(loadResponsiveCaptureFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenDiscoverNoticeAccepted.value = false;
    DiscoverController.clearCatalogueMemoryCache();
  });

  for (final update in [false, true]) {
    testWidgets(
      'real ${update ? 'update' : 'install'} callback is visible before held RPC, and cancellation writes nothing',
      (tester) async {
        final rig = _Rig(await SharedPreferences.getInstance(), update: update);
        await tester.pumpWidget(rig.app());
        await _open(tester);
        await _begin(tester, rig);
        expect(rig.writes, isEmpty);
        expect(find.textContaining('fixture_run'), findsWidgets);
        expect(find.byKey(const Key('discover-confirm-sha')), findsOneWidget);
        await tester.tap(find.byKey(const Key('discover-confirm-cancel')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(rig.writes, isEmpty);
        await _begin(tester, rig);
        await _confirm(tester, rig);
        expect(rig.writes, hasLength(1));
        expect(rig.writes.single['action'], update ? 'update' : 'install');
        if (!update) {
          expect(rig.writes.single['ref'], _sha);
          expect(
            rig.writes.single['identifier'],
            'https://example.invalid/fixture',
          );
          expect(rig.writes.single.containsKey('catalog_name'), isFalse);
        }
        expect(rig.mutation.isCompleted, isFalse);
        expect(
          find.byKey(const Key('discover-operation-bar-pinned')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byKey(const Key('discover-operation-bar-pinned')),
              )
              .value,
          isNull,
        );
        final semantics = tester.widget<Semantics>(
          find.byKey(const Key('discover-operation-plugin:fixture-pinned')),
        );
        expect(semantics.properties.liveRegion, isTrue);
        await captureResponsiveWidget(
          tester,
          rig.capture,
          update ? 'update-progress' : 'install-progress',
        );
        rig.installed = true;
        rig.version = '2.0';
        rig.enabled = false;
        rig.mutation.complete({
          'ok': true,
          'name': 'fixture',
          'enabled': false,
          'gateway_reloaded': true,
          'missing_env': ['PLUGIN_KEY'],
        });
        await _until(
          tester,
          () => find.text('Needs setup').evaluate().isNotEmpty,
        );
        expect(find.textContaining('PLUGIN_KEY'), findsWidgets);
        expect(find.text('Ready on gateway'), findsNothing);
        await captureResponsiveWidget(
          tester,
          rig.capture,
          update ? 'update-setup' : 'install-setup',
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'owned route exit/re-entry keeps dispatched operation and its receipt without replay',
    (tester) async {
      final rig = _Rig(await SharedPreferences.getInstance());
      await tester.pumpWidget(rig.app());
      await _open(tester);
      await _begin(tester, rig);
      await _confirm(tester, rig);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await _open(tester);
      expect(
        find.byKey(const Key('discover-operation-bar-pinned')),
        findsOneWidget,
      );
      final sibling = rig.controller();
      await sibling.loadInitial();
      final duplicate = await sibling.installPlugin(
        catalogName: 'fixture',
        identifier: 'https://example.invalid/fixture',
        ref: _sha,
      );
      expect(duplicate, isNull);
      expect(rig.writes, hasLength(1));
      rig.installed = true;
      rig.version = '2.0';
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'enabled': true,
        'gateway_reloaded': true,
      });
      await _until(
        tester,
        () => find.text('Ready on gateway').evaluate().isNotEmpty,
      );
      expect(rig.writes, hasLength(1));
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await _open(tester);
      await _until(
        tester,
        () => find.text('Ready on gateway').evaluate().isNotEmpty,
      );
      final journal = jsonDecode(
        rig.prefs.getString(SharedPreferencesDiscoverInstallStore.storageKey)!,
      );
      expect('$journal', contains('completed'));
      sibling.dispose();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'detail keeps pinned busy feedback; unknown outcome never retries automatically',
    (tester) async {
      final rig = _Rig(await SharedPreferences.getInstance(), update: true);
      await tester.pumpWidget(rig.app());
      await _open(tester);
      await _begin(tester, rig, detail: true);
      await _confirm(tester, rig);
      expect(
        find.byKey(const Key('discover-operation-bar-detail')),
        findsOneWidget,
      );
      final update = tester.widget<FilledButton>(
        find.byKey(const Key('discover-detail-update')),
      );
      expect(update.onPressed, isNull);
      rig.mutation.completeError(TimeoutException('Lost reply'));
      await _until(
        tester,
        () =>
            find.textContaining('Outcome unknown. Check').evaluate().isNotEmpty,
      );
      expect(rig.writes, hasLength(1));
      final check = find
          .widgetWithText(OutlinedButton, 'Check gateway state')
          .last;
      await tester.ensureVisible(check);
      await tester.tap(check);
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.writes, hasLength(1));
      expect(find.textContaining('Outcome unknown. Check'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'held completion is fenced by A to B to A and explicit disposal',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance(), update: true);
      final controller = rig.controller();
      await controller.loadInitial();
      final item = controller.buildPluginItems().single;
      final flight = controller.updatePlugin(item);
      await rig.dispatched.future;
      final empty = CapabilityAdmin(
        rest: (method, path, {query, body, timeout}) async =>
            const CapabilityResponse(200, '{"entries":[]}'),
        rpc: (method, params) async => {'plugins': <Object>[]},
      );
      final other = DiscoverOwnerSnapshot.fromConnection(
        SavedConnection(
          id: rig.owner.connectionId,
          label: 'Other account',
          host: 'fixture.invalid',
          port: 8642,
          apiKey: 'other-key',
          gatewayProfile: 'personal',
        ),
        gatewayIdentity: rig.identity,
      );
      controller.updateBinding(admin: empty, nextOwner: other);
      expect(controller.latestOperation, isNull);
      controller.updateBinding(admin: empty, nextOwner: rig.owner);
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'gateway_reloaded': true,
      });
      expect(await flight, isNull);
      await controller.loadInitial();
      expect(
        controller.operationFor('plugin:fixture')?.stage,
        isNot(DiscoverOperationStage.ready),
      );
      expect(controller.installedPlugins, isEmpty);
      controller.dispose();
    },
  );

  testWidgets(
    'ACK stays verifying until fresh inventory confirms enabled state',
    (tester) async {
      final rig = _Rig(await SharedPreferences.getInstance(), update: true);
      await tester.pumpWidget(rig.app());
      await _open(tester);
      await _begin(tester, rig);
      await _confirm(tester, rig);
      rig.inventoryGate = Completer<Map<String, dynamic>>();
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'gateway_reloaded': true,
      });
      await _until(
        tester,
        () => find.text('Checking gateway state…').evaluate().isNotEmpty,
      );
      expect(find.text('Ready on gateway'), findsNothing);
      expect(
        find.byKey(const Key('discover-operation-bar-pinned')),
        findsOneWidget,
      );
      rig.inventoryGate!.complete({
        'plugins': [
          {
            'name': 'fixture',
            'key': 'fixture',
            'catalog_name': 'fixture',
            'status': 'enabled',
            'version': '2.0',
            'installed_sha': _sha,
          },
        ],
      });
      await _until(
        tester,
        () => find.text('Ready on gateway').evaluate().isNotEmpty,
      );
      expect(rig.writes, hasLength(1));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    '320px 2x RTL progress and failed receipt remain readable and redact credentials',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final rig = _Rig(await SharedPreferences.getInstance(), update: true);
      await tester.pumpWidget(rig.app(locale: const Locale('ar'), scale: 2));
      await _open(tester);
      await _begin(tester, rig);
      await _confirm(tester, rig);
      expect(
        find.byKey(const Key('discover-operation-bar-pinned')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await captureResponsiveWidget(
        tester,
        rig.capture,
        'update-progress-320-rtl-2x',
      );
      rig.mutation.completeError(
        const CapabilityException(
          'Gateway refused: Authorization: Bearer secret-not-for-display',
          statusCode: 403,
        ),
      );
      await _until(
        tester,
        () => find.text('فشل الإجراء').evaluate().isNotEmpty,
      );
      expect(find.textContaining('secret-not-for-display'), findsNothing);
      expect(
        rig.prefs.getString(SharedPreferencesDiscoverInstallStore.storageKey),
        isNot(contains('secret-not-for-display')),
      );
      expect(tester.takeException(), isNull);
      await captureResponsiveWidget(
        tester,
        rig.capture,
        'update-error-320-rtl-2x',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'restart receipt is not ready and does not restart or enable automatically',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance(), update: true);
      final controller = rig.controller();
      addTearDown(controller.dispose);
      await controller.loadInitial();
      final flight = controller.updatePlugin(
        controller.buildPluginItems().single,
      );
      await rig.dispatched.future;
      rig.version = '2.0';
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'restart_required': true,
        'gateway_reloaded': false,
      });
      await flight;
      expect(
        controller.operationFor('plugin:fixture')?.stage,
        DiscoverOperationStage.restartRequired,
      );
      expect(rig.writes, hasLength(1));
      expect(rig.writes.single['action'], 'update');
    },
  );

  test(
    'explicit dispose rejects a held update and preserves conservative durable receipt',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance(), update: true);
      final controller = rig.controller();
      await controller.loadInitial();
      final flight = controller.updatePlugin(
        controller.buildPluginItems().single,
      );
      await rig.dispatched.future;
      controller.dispose();
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'gateway_reloaded': true,
      });
      expect(await flight, isNull);
      expect(controller.postInstallNoteFor('plugin:fixture'), isNull);
      final records = await SharedPreferencesDiscoverInstallStore()
          .loadForOwner(rig.owner.durableOwnerKey);
      expect(records['operation:plugin:fixture']?.blocksNewInstall, isTrue);
      expect(rig.writes, hasLength(1));
    },
  );

  testWidgets('320px 2x RTL setup shows required keys and manual recovery', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final rig = _Rig(await SharedPreferences.getInstance(), update: true);
    await tester.pumpWidget(rig.app(locale: const Locale('ar'), scale: 2));
    await _open(tester);
    await _begin(tester, rig);
    await _confirm(tester, rig);
    rig.enabled = false;
    rig.version = '2.0';
    rig.mutation.complete({
      'ok': true,
      'name': 'fixture',
      'gateway_reloaded': true,
      'activation': {
        'missing_dependencies': ['fixture-sdk'],
      },
    });
    final setup = AppLocalizations.of(
      rig.capture.currentContext!,
    )!.ng_discover_status_needs_setup;
    await _until(tester, () => find.text(setup).evaluate().isNotEmpty);
    expect(find.textContaining('PLUGIN_KEY'), findsWidgets);
    expect(find.textContaining('fixture-sdk'), findsWidgets);
    expect(tester.takeException(), isNull);
    await captureResponsiveWidget(
      tester,
      rig.capture,
      'update-setup-320-rtl-2x',
    );
    expect(rig.writes, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'install activation load_error is retained as sanitized failure, not ready',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final controller = rig.controller();
      addTearDown(controller.dispose);
      await controller.loadInitial();
      final flight = controller.installPlugin(
        catalogName: 'fixture',
        identifier: 'https://example.invalid/fixture',
        ref: _sha,
      );
      await rig.dispatched.future;
      rig.installed = true;
      rig.version = '2.0';
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'enabled': true,
        'gateway_reloaded': true,
        'activation': {
          'load_error': 'Missing runtime SDK; api_key=not-for-display',
        },
      });
      await flight;
      expect(
        controller.operationFor('plugin:fixture')?.stage,
        DiscoverOperationStage.failed,
      );
      expect(
        controller.operationFor('plugin:fixture')?.error,
        contains('Missing runtime SDK'),
      );
      expect(
        controller.operationFor('plugin:fixture')?.error,
        isNot(contains('not-for-display')),
      );
      expect(
        controller.postInstallNoteFor('plugin:fixture')?.loadError,
        isNot(contains('not-for-display')),
      );
      expect(rig.writes, hasLength(1));
    },
  );

  test(
    'terminal journal is bounded without discarding unresolved acceptance',
    () async {
      final store = SharedPreferencesDiscoverInstallStore();
      for (var i = 0; i < 40; i++) {
        final operation = DiscoverOperation(
          keyId: 'plugin:history-$i',
          itemName: 'History $i',
          verb: 'install',
          stage: DiscoverOperationStage.ready,
          updatedAtMs: i,
        );
        await store.put(
          'bounded-fixture',
          DiscoverInstallRecord(
            keyId: 'operation:plugin:history-$i',
            kind: 'operation',
            itemName: operation.itemName,
            identifier: '',
            status: DiscoverInstallStatus.completed,
            updatedAtMs: i,
            operation: operation,
          ),
        );
      }
      await store.put(
        'bounded-fixture',
        const DiscoverInstallRecord(
          keyId: 'operation:pending',
          kind: 'operation',
          itemName: 'Pending',
          identifier: '',
          status: DiscoverInstallStatus.outcomeUnknown,
        ),
      );
      final restored = await store.loadForOwner('bounded-fixture');
      expect(
        restored.values.where(
          (record) => record.status == DiscoverInstallStatus.completed,
        ),
        hasLength(32),
      );
      expect(restored['operation:pending']?.blocksNewInstall, isTrue);
    },
  );

  test(
    'all 14 operation translations preserve the confirmation placeholder',
    () {
      final en =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
              as Map<String, dynamic>;
      final keys = en.keys
          .where((key) => key.startsWith('ng_discover_operation_'))
          .toSet();
      final files = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.arb'))
          .toList();
      expect(files, hasLength(15));
      for (final file in files) {
        final values =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        expect(values.keys.toSet(), containsAll(keys));
        expect(
          values['ng_discover_operation_confirm_update'],
          contains('{name}'),
        );
        if (!file.path.endsWith('app_en.arb')) {
          for (final key in keys) {
            expect(
              values[key],
              isNot(en[key]),
              reason: '${file.path}: $key must be translated',
            );
          }
        }
      }
    },
  );

  test(
    'setup receipt hydrates under a fresh gateway identity from the physical journal',
    () async {
      final rig = _Rig(await SharedPreferences.getInstance());
      final controller = rig.controller();
      await controller.loadInitial();
      final flight = controller.installPlugin(
        catalogName: 'fixture',
        identifier: 'https://example.invalid/fixture',
        ref: _sha,
      );
      await rig.dispatched.future;
      rig.installed = true;
      rig.version = '2.0';
      rig.enabled = false;
      rig.mutation.complete({
        'ok': true,
        'name': 'fixture',
        'enabled': false,
        'gateway_reloaded': true,
        'missing_env': ['PLUGIN_KEY'],
      });
      await flight;
      controller.dispose();
      final freshOwner = DiscoverOwnerSnapshot.fromConnection(
        SavedConnection(
          id: rig.owner.connectionId,
          label: 'Fresh transport',
          host: 'fixture.invalid',
          port: 8642,
          apiKey: 'fixture-only-key',
          gatewayProfile: 'work',
        ),
        gatewayIdentity: Object(),
      );
      expect(freshOwner.durableOwnerKey, rig.owner.durableOwnerKey);
      final fresh = DiscoverController(
        admin: rig.admin,
        owner: freshOwner,
        prefs: rig.prefs,
        initialKindFilter: DiscoverKindFilter.plugins,
        cacheMetadata: true,
        cacheDirectoryProvider: () async => null,
      );
      addTearDown(fresh.dispose);
      await fresh.loadInitial();
      expect(
        fresh.operationFor('plugin:fixture')?.stage,
        DiscoverOperationStage.needsSetup,
      );
      expect(
        fresh.operationFor('plugin:fixture')?.missingEnv,
        contains('PLUGIN_KEY'),
      );
      expect(fresh.operationFor('plugin:fixture')?.enabled, isFalse);
      expect(rig.writes, hasLength(1));
    },
  );
}
