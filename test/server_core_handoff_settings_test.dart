import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/server_plugins.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/ui/server_plugins_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway extends NextGenGateway {
  _Gateway(String id)
    : super(
        SavedConnection(
          id: id,
          label: id,
          host: '127.0.0.1',
          port: 9119,
          apiKey: '',
          desktopGatewayUrl: 'http://127.0.0.1:9119',
        ),
      );
  Map<String, dynamic> capabilities = {'driver': true, 'features': <String>[]};
  Object? capabilityError;
  Completer<Map<String, dynamic>>? heldCapabilities;
  bool acknowledgeOnly = false;
  bool installed = false;
  final calls = <(String, Map<String, dynamic>)>[];

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls.add((method, Map.of(params)));
    if (method == 'groups.capabilities') {
      if (capabilityError != null) throw capabilityError!;
      return heldCapabilities?.future ?? capabilities;
    }
    if (method != 'plugins.manage') {
      throw StateError('unexpected method $method');
    }
    if (params['action'] == 'list') {
      return {
        'plugins': [
          if (installed) {'name': 'ares_phone', 'status': 'enabled'},
        ],
      };
    }
    if (params['action'] == 'install') {
      if (!acknowledgeOnly) installed = true;
      return {'ok': true};
    }
    throw StateError('unexpected action');
  }
}

Widget _app(ServerPluginHost host) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (_, child) => NgLocalizationScope(child: child!),
  home: NgServerPluginsPage(host: host),
);
Finder _key(String key) => find.byKey(ValueKey(key));
Future<void> _show(WidgetTester tester, ServerPluginHost host) async {
  tester.view.physicalSize = const Size(500, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(host));
  await tester.pumpAndSettle();
}

Future<void> _install(WidgetTester tester) async {
  final button = _key('server-plugin-install-ares_phone');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(_key('server-plugin-confirm'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'existing Settings Core card opens maintenance with no automatic mutation',
    (tester) async {
      final gateway = _Gateway('maintenance-surface');
      addTearDown(gateway.dispose);
      final manager = ConnectionManager(await SharedPreferences.getInstance());
      tester.view.physicalSize = const Size(600, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => NgLocalizationScope(child: child!),
          home: NgScope(
            connManager: manager,
            gateway: gateway,
            connections: [gateway.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: const NgServerPluginsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_key('server-core-maintenance'));
      await tester.pumpAndSettle();
      // The guided flow starts read-only; mutation controls must not be
      // exposed until inspection proves the matching server state.
      expect(_key('maintenance-inspect'), findsOneWidget);
      expect(find.text('Not checked yet'), findsOneWidget);
      expect(find.textContaining('Checking is read-only'), findsOneWidget);
      for (final operation in ['stage', 'apply', 'activate']) {
        expect(_key('maintenance-$operation'), findsNothing);
      }
      expect(
        gateway.calls.every(
          (call) =>
              call.$1 == 'plugins.manage' || call.$1 == 'groups.capabilities',
        ),
        isTrue,
      );
    },
  );

  test('only exact native feature with a running driver proves support', () {
    for (final raw in <Map<String, dynamic>>[
      {},
      {
        'features': [groupCompletionHandoffFeature],
      },
      {
        'driver': 'true',
        'features': [groupCompletionHandoffFeature],
      },
      {
        'driver': true,
        'features': {groupCompletionHandoffFeature: true},
      },
      {
        'driver': true,
        'features': [groupCompletionHandoffFeature, null],
      },
      {
        'driver': true,
        'features': [groupCompletionHandoffFeature],
        'ok': false,
      },
      {
        'driver': true,
        'features': [groupCompletionHandoffFeature],
        'error': 'denied',
      },
      {
        'plugins': [
          {'name': groupCompletionHandoffFeature, 'status': 'enabled'},
        ],
      },
    ]) {
      expect(
        groupCompletionSupport(raw),
        GroupCompletionSupport.unknown,
        reason: '$raw',
      );
    }
    for (final raw in <Map<String, dynamic>>[
      {'driver': true, 'features': <String>[]},
      {
        'driver': true,
        'features': ['kanban_completion_handoff_v2'],
      },
      {
        'driver': false,
        'features': [groupCompletionHandoffFeature],
      },
    ]) {
      expect(
        groupCompletionSupport(raw),
        GroupCompletionSupport.coreUpdateRequired,
      );
    }
    expect(
      groupCompletionSupport({
        'driver': true,
        'features': [groupCompletionHandoffFeature],
      }),
      GroupCompletionSupport.supported,
    );
  });

  testWidgets(
    'Settings uses typed plugin installer; plugin success is not Core readiness',
    (tester) async {
      final gateway = _Gateway('typed');
      addTearDown(gateway.dispose);
      await _show(tester, GatewayServerPluginHost(gateway));
      expect(_key('server-core-handoff-coreUpdateRequired'), findsOneWidget);
      expect(
        find.textContaining('Plugins cannot add this Core feature'),
        findsOneWidget,
      );
      await _install(tester);
      final installs = gateway.calls
          .where((c) => c.$2['action'] == 'install')
          .toList();
      expect(installs.single.$1, 'plugins.manage');
      expect(
        installs.single.$2,
        serverPlugins
            .singleWhere((s) => s.id == ServerPluginId.phone)
            .installParams,
      );
      expect(_key('server-core-handoff-supported'), findsNothing);
      expect(_key('server-core-handoff-coreUpdateRequired'), findsOneWidget);
      expect(
        gateway.calls.where((c) => c.$1 == 'groups.capabilities').length,
        2,
      );
      expect(
        gateway.calls.every(
          (c) => c.$1 == 'plugins.manage' || c.$1 == 'groups.capabilities',
        ),
        isTrue,
      );
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'acknowledgement without installed readback does not announce success',
    (tester) async {
      final gateway = _Gateway('ack')..acknowledgeOnly = true;
      addTearDown(gateway.dispose);
      await _show(tester, GatewayServerPluginHost(gateway));
      await _install(tester);
      expect(find.text('ares_phone is installed.'), findsNothing);
      expect(_key('server-plugin-error-ares_phone'), findsOneWidget);
      expect(_key('server-core-handoff-supported'), findsNothing);
    },
  );

  testWidgets(
    'fresh native capability readback changes status; errors return unknown',
    (tester) async {
      final gateway = _Gateway('readback');
      addTearDown(gateway.dispose);
      await _show(tester, GatewayServerPluginHost(gateway));
      gateway.capabilities = {
        'driver': true,
        'features': [groupCompletionHandoffFeature],
      };
      await tester.tap(_key('server-core-handoff-refresh'));
      await tester.pumpAndSettle();
      expect(_key('server-core-handoff-supported'), findsOneWidget);
      gateway.capabilityError = StateError('method not found');
      await tester.tap(_key('server-core-handoff-refresh'));
      await tester.pumpAndSettle();
      expect(_key('server-core-handoff-unknown'), findsOneWidget);
      expect(_key('server-core-handoff-supported'), findsNothing);
      expect(gateway.calls.where((c) => c.$2['action'] == 'install'), isEmpty);
    },
  );

  testWidgets('cancel causes no installation or activation', (tester) async {
    final gateway = _Gateway('cancel');
    addTearDown(gateway.dispose);
    await _show(tester, GatewayServerPluginHost(gateway));
    await tester.ensureVisible(_key('server-plugin-install-ares_phone'));
    await tester.tap(_key('server-plugin-install-ares_phone'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      gateway.calls.where(
        (c) => c.$2['action'] != 'list' && c.$1 != 'groups.capabilities',
      ),
      isEmpty,
    );
  });

  testWidgets(
    'A-B-A invalidates old consent even when returning to identical host',
    (tester) async {
      final a = _Gateway('a');
      final b = _Gateway('b');
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      final hostA = GatewayServerPluginHost(a);
      final hostB = GatewayServerPluginHost(b);
      await _show(tester, hostA);
      await tester.ensureVisible(_key('server-plugin-install-ares_phone'));
      await tester.tap(_key('server-plugin-install-ares_phone'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(hostB));
      await tester.pump();
      await tester.pumpWidget(_app(hostA));
      await tester.pump();
      await tester.tap(_key('server-plugin-confirm'));
      await tester.pumpAndSettle();
      expect(
        [...a.calls, ...b.calls].where((c) => c.$2['action'] == 'install'),
        isEmpty,
      );
    },
  );

  testWidgets(
    'account mutation fences held read and confirmed write, including ABA',
    (tester) async {
      final gateway = _Gateway('epoch');
      addTearDown(gateway.dispose);
      final host = GatewayServerPluginHost(gateway);
      await _show(tester, host);
      await tester.ensureVisible(_key('server-plugin-install-ares_phone'));
      await tester.tap(_key('server-plugin-install-ares_phone'));
      await tester.pumpAndSettle();
      final mutation = ConnectionMutationBarrier.begin(['epoch']);
      mutation.release();
      await tester.tap(_key('server-plugin-confirm'));
      await tester.pumpAndSettle();
      expect(gateway.calls.where((c) => c.$2['action'] == 'install'), isEmpty);
      expect(_key('server-core-handoff-unknown'), findsOneWidget);
      expect(host.isCurrent, isFalse);
      await expectLater(host.install(serverPlugins.last), throwsStateError);
    },
  );

  test(
    'held capability result cannot survive account epoch replacement',
    () async {
      final gateway = _Gateway('held')..heldCapabilities = Completer();
      addTearDown(gateway.dispose);
      final host = GatewayServerPluginHost(gateway);
      final pending = host.groupCompletion();
      final assertion = expectLater(pending, throwsStateError);
      final mutation = ConnectionMutationBarrier.begin(['held']);
      mutation.release();
      gateway.heldCapabilities!.complete({
        'driver': true,
        'features': [groupCompletionHandoffFeature],
      });
      await assertion;
    },
  );

  test(
    'all supported locales explicitly translate Core status in source order',
    () {
      final english =
          jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
      final keys = english.keys
          .cast<String>()
          .where((k) => k.startsWith('ng_core_handoff_'))
          .toList();
      expect(keys, hasLength(4));
      for (final locale in AppLocalizations.supportedLocales) {
        final tag = [
          locale.languageCode,
          locale.scriptCode ?? locale.countryCode,
        ].whereType<String>().join('_');
        final arb =
            jsonDecode(File('lib/l10n/app_$tag.arb').readAsStringSync()) as Map;
        expect(arb.keys.where(keys.contains).toList(), keys);
        for (final key in keys) {
          expect(arb[key], isA<String>());
          if (tag != 'en') {
            expect(arb[key], isNot(english[key]), reason: '$tag $key');
          }
        }
      }
    },
  );
}
