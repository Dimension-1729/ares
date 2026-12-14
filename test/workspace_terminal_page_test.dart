import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/device_terminal.dart';
import 'package:hermes_android/core/workspace/terminal_page.dart';
import 'package:hermes_android/core/workspace/workspace_registry.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_home.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:xterm/xterm.dart';

import 'support/parallel_workspace_fixture.dart';

Future<Set<int>> _ptyPids() async {
  if (Platform.isWindows) {
    final result = await Process.run('tasklist', [
      '/FI',
      'IMAGENAME eq ares-pty.exe',
      '/FO',
      'CSV',
      '/NH',
    ]);
    final pids = <int>{};
    for (final line in (result.stdout as String).split(RegExp(r'\r?\n'))) {
      final parts = line.split('","');
      if (parts.length >= 2) {
        final parsed = int.tryParse(parts[1].replaceAll('"', '').trim());
        if (parsed != null) pids.add(parsed);
      }
    }
    return pids;
  }
  final result = await Process.run('pgrep', ['-x', 'ares-pty']);
  return {
    for (final line in (result.stdout as String).split('\n'))
      if (int.tryParse(line) != null) int.parse(line),
  };
}

/// Widget tests freeze real process and file futures until [WidgetTester.runAsync].
Future<Set<int>> _livePids(WidgetTester tester) async {
  final pids = await tester.runAsync(_ptyPids);
  expect(pids, isNotNull);
  return pids!;
}

Future<void> _frames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _openWorkspace(
  WidgetTester tester, {
  required bool nextGen,
}) async {
  await tester.tap(find.text('More').last);
  await _frames(tester);
  await tester.tap(find.text('Parallel workspace'));
  await _frames(tester);
  await tester.tap(find.byTooltip('Add chat'));
  await _frames(tester);
  await tester.tap(find.text('Chat alpha').last);
  await _frames(tester);
  await tester.tap(find.byTooltip('Workspace tools'));
  await _frames(tester);
  await tester.tap(find.text('Terminals').last);
  await _frames(tester);
  expect(find.byType(TerminalPage), findsOneWidget);
  expect(
    find.text('Choose + to open a terminal. No shell starts automatically.'),
    findsOneWidget,
  );
  await tester.tap(find.byTooltip('New terminal'));
  await _frames(tester);
  expect(find.text('Gateway host terminal'), findsOneWidget);
  expect(find.text('Verified SSH terminal'), findsOneWidget);
  expect(
    find.text(
      LocalTerminal.supported
          ? 'This device (local shell)'
          : 'Local shell unavailable on mobile',
    ),
    findsOneWidget,
  );
  // Dismiss the menu before the next assertion. nextGen is unused beyond
  // documenting which shell opened the same page.
  expect(nextGen, isNotNull);
  await tester.tapAt(const Offset(10, 10));
  await _frames(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocalTerminal.supportedOverride = null;
  });

  testWidgets('NextGen workspace opens the terminal page without a shell', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 920);
    addTearDown(tester.view.reset);
    final fixture = ParallelFixture(profile: 'profile A', dashboard: true);
    final manager = _Accounts(
      await SharedPreferences.getInstance(),
      ParallelFixtureGateway(fixture),
    );
    final before = await _livePids(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NextGenHome(
          connManager: manager,
          testGatewayFactory: (_) => manager.selected,
        ),
      ),
    );
    await _frames(tester);
    await _openWorkspace(tester, nextGen: true);
    expect(await _livePids(tester), before);
  });

  Future<ParallelFixture> pumpNextGen(
    WidgetTester tester,
    ParallelFixture fixture,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 920);
    addTearDown(tester.view.reset);
    final manager = _Accounts(
      await SharedPreferences.getInstance(),
      ParallelFixtureGateway(fixture),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NextGenHome(
          connManager: manager,
          testGatewayFactory: (_) => manager.selected,
        ),
      ),
    );
    await _frames(tester);
    await tester.tap(find.text('More').last);
    await _frames(tester);
    return fixture;
  }

  testWidgets(
    'NextGen Hermes CLI row is unavailable on a plain-HTTP LAN gateway',
    (tester) async {
      final fixture = await pumpNextGen(
        tester,
        ParallelFixture(profile: 'profile A', dashboard: true),
      );
      final row = find.byKey(const ValueKey('ng-more-cli-unavailable'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Hermes CLI')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Needs an HTTPS or same-device gateway connection. A plain-HTTP '
          'network gateway cannot open a host terminal.',
        ),
        findsOneWidget,
      );
      expect(find.text('Open a terminal and run hermes'), findsNothing);
      await tester.tap(find.text('Hermes CLI'));
      await _frames(tester);
      expect(find.byType(TerminalPage), findsNothing);
      expect(
        fixture.requests.where((u) => u.path.contains('host-terminal')),
        isEmpty,
      );
    },
  );

  for (final emptyRoster in [false, true]) {
    testWidgets(
      'NextGen Hermes CLI row on a secure gateway asks before any host shell'
      '${emptyRoster ? ' (no chats)' : ''}',
      (tester) async {
        final fixture = await pumpNextGen(
          tester,
          ParallelFixture(
            profile: 'profile A',
            dashboard: true,
            emptyRoster: emptyRoster,
            secure: true,
          ),
        );
        expect(
          find.byKey(const ValueKey('ng-more-cli-unavailable')),
          findsNothing,
        );
        expect(find.text('Open a terminal and run hermes'), findsOneWidget);
        await tester.tap(find.text('Hermes CLI'));
        await _frames(tester);
        expect(find.byType(TerminalPage), findsOneWidget);
        expect(find.text('Open a gateway shell?'), findsOneWidget);
        expect(
          find.text(
            "Start a shell on parallel.invalid:9119 in the gateway's default "
            'folder, then run hermes. This is not a device shell.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancel'));
        await _frames(tester);
        expect(find.byType(TerminalView), findsNothing);
        expect(
          find.text('Hermes CLI has not started. Choose + to open a terminal.'),
          findsOneWidget,
        );
        expect(
          fixture.requests.where(
            (u) =>
                u.path.contains('host-terminal') ||
                u.path.contains('socket-ticket'),
          ),
          isEmpty,
        );
      },
    );
  }

  test(
    'workspace Terminals still require a chat; only the CLI page omits it',
    () {
      final terminals = aresWorkspaceRegistry.page('chat.terminals')!;
      expect(terminals.requiresSession, isTrue);
      final fixture = ParallelFixture();
      expect(
        terminals.reason(
          WorkspaceTarget(fixture.connection, null, true, () => true),
        ),
        isNotNull,
      );
    },
  );

  testWidgets('a phone shows the local shell as unavailable', (tester) async {
    LocalTerminal.supportedOverride = false;
    addTearDown(() => LocalTerminal.supportedOverride = null);
    final fixture = ParallelFixture();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TerminalPage(
            target: WorkspaceTarget(
              fixture.connection,
              null,
              false,
              () => true,
            ),
          ),
        ),
      ),
    );
    await _frames(tester);
    await tester.tap(find.byTooltip('New terminal'));
    await _frames(tester);
    final item = tester.widget<PopupMenuItem<String>>(
      find.widgetWithText(
        PopupMenuItem<String>,
        'Local shell unavailable on mobile',
      ),
    );
    expect(item.enabled, isFalse);
    expect(find.byType(TerminalView), findsNothing);
  });
}

class _Accounts extends ConnectionManager {
  _Accounts(super.prefs, this.selected);
  final ParallelFixtureGateway selected;
  @override
  Future<List<SavedConnection>> loadConnectionsWithSecrets() async => [
    selected.connection,
  ];
}
