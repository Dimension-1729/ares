import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/room_contract_fixture.dart';
import 'support/task_allocation_fixture.dart';
import 'support/discover_cache_capture.dart'
    show loadResponsiveCaptureFonts, captureCacheWidget;

Widget allocationApp(
  RemoteWorkspaceOwner owner,
  TaskAllocationGateway gateway, {
  bool group = true,
  bool narrow = false,
  GlobalKey? captureBoundary,
}) => MaterialApp(
  theme: ThemeData(
    fontFamily: 'Geist',
    fontFamilyFallback: const ['AresCaptureArabic'],
  ),
  locale: Locale(narrow ? 'ar' : 'en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(narrow ? 2 : 1)),
    child: RepaintBoundary(key: captureBoundary, child: child!),
  ),
  home: group
      ? BotRoomScreen(
          owner: owner,
          route: owner.route(),
          connection: botsReviewConnection,
          room: RoomSummary.fromJson(gateway.state['room'] as Map),
        )
      : BotsScreen(
          owner: owner,
          route: owner.route(),
          connection: botsReviewConnection,
        ),
);

Future<void> openAllocation(WidgetTester tester, {bool assign = false}) async {
  // In a group the create/assign menu lives in the group tasks popup.
  if (find.byKey(const Key('group-task-actions')).evaluate().isEmpty &&
      find.byType(BotRoomScreen).evaluate().isNotEmpty) {
    await botsShown(tester, find.byKey(const Key('room-tasks-open')));
    await tester.tap(find.byKey(const Key('room-tasks-open')));
    await botsStep(tester, 6);
  }
  await botsShown(tester, find.byKey(const Key('group-task-actions')));
  await tester.tap(find.byKey(const Key('group-task-actions')));
  await botsStep(tester, 3);
  final l = AppLocalizations.of(
    tester.element(find.byKey(const Key('group-task-actions'))),
  )!;
  await tester.tap(
    find.text(assign ? l.group_task_assign : l.group_task_create).last,
  );
  await botsStep(tester, 7);
  await botsShown(tester, find.byKey(const Key('group-task-assignee')));
}

Future<void> pickAgent(WidgetTester tester, String name) async {
  final field = find.byKey(const Key('group-task-assignee'));
  await tester.ensureVisible(field);
  await tester.tap(field);
  await botsStep(tester, 3);
  await tester.tap(find.text(name).last);
  await botsStep(tester, 3);
}

Future<void> createDraft(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('group-task-title')),
    'Allocation contract task',
  );
  await tester.enterText(
    find.byKey(const Key('group-task-body')),
    'Native validation',
  );
  await pickAgent(tester, 'workbot');
}

void main() {
  setUpAll(() async {
    await loadResponsiveCaptureFonts();
    final font = File('/System/Library/Fonts/SFArabic.ttf');
    if (font.existsSync()) {
      await (FontLoader('AresCaptureArabic')..addFont(
            Future.value(ByteData.sublistView(font.readAsBytesSync())),
          ))
          .load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final group in [true, false]) {
    testWidgets(
      '${group ? 'BotRoomScreen' : 'BotsScreen'} creates and really reassigns exact board card without inference',
      (tester) async {
        final fixture = RoomContractFixture();
        final gateway = TaskAllocationGateway(fixture);
        final transport = TaskAllocationHttp(fixture);
        final owner = roomContractOwner(gateway, transport);
        await tester.pumpWidget(allocationApp(owner, gateway, group: group));
        await openAllocation(tester);
        final dockBoardReads = transport.boardReads;
        expect(transport.writes, isEmpty);
        await createDraft(tester);
        expect(transport.writes, isEmpty);
        await tester.tap(find.byKey(const Key('group-task-submit')));
        await botsStep(tester, 10);
        expect(transport.writes, hasLength(1));
        expect(
          jsonDecode(transport.writes.single.body),
          containsPair('assignee', 'workbot'),
        );
        expect(
          transport.writes.single.url.queryParameters['board'],
          fixture.boardName,
        );
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is SelectableText &&
                (w.data?.contains('Saved and verified') ?? false),
          ),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is SelectableText &&
                (w.data?.contains('${fixture.boardName} / ${fixture.taskId}') ??
                    false),
          ),
          findsOneWidget,
        );
        if (group) {
          expect(find.textContaining('Board task only:'), findsOneWidget);
          expect(
            transport.boardReads,
            dockBoardReads,
            reason: 'Room entry must never discover a whole-board task list',
          );
        }
        final receiptLink = find.text('Open board task');
        await tester.ensureVisible(receiptLink);
        await tester.tap(receiptLink);
        await botsStep(tester, 4);
        expect(find.byKey(const Key('group-task-saved-card')), findsOneWidget);
        await tester.tap(find.text('Close').last);
        await botsStep(tester, 5);
        expect(find.byKey(const Key('group-task-saved-card')), findsNothing);
        await tester.tap(find.text('Close'));
        await botsStep(tester, 3);
        await openAllocation(tester, assign: true);
        final card = find.byKey(
          ValueKey('group-task-card-${fixture.boardName}'),
        );
        await tester.tap(card);
        await botsStep(tester, 3);
        await tester.tap(find.textContaining(fixture.taskId).last);
        await botsStep(tester, 3);
        await pickAgent(tester, 'researchbot');
        await tester.tap(find.byKey(const Key('group-task-submit')));
        await botsStep(tester, 10);
        expect(transport.writes, hasLength(2));
        expect(
          transport.writes.last.url.path,
          endsWith('/tasks/${fixture.taskId}/reassign'),
        );
        expect(jsonDecode(transport.writes.last.body), {
          'profile': 'researchbot',
          'reclaim_first': true,
        });
        expect((transport.detail['task'] as Map)['assignee'], 'researchbot');
        expect(
          gateway.calls.where(
            (c) =>
                c.method == 'groups.send' ||
                c.method == 'groups.continue' ||
                c.method == 'session.send',
          ),
          isEmpty,
        );
        if (group) {
          const path = String.fromEnvironment('TASK_ALLOCATION_WIRE_CAPTURE');
          if (path.isNotEmpty) {
            await tester.runAsync(
              () => File(path).writeAsString(jsonEncode(transport.wire)),
            );
          }
        }
        await tester.pumpWidget(const SizedBox());
        owner.close();
      },
    );
  }

  testWidgets(
    'group chooser excludes peer and nonmembers; revoked membership prevents write',
    (tester) async {
      final f = RoomContractFixture();
      final g = TaskAllocationGateway(f);
      final h = TaskAllocationHttp(f);
      final owner = roomContractOwner(g, h);
      await tester.pumpWidget(allocationApp(owner, g));
      await openAllocation(tester);
      await tester.ensureVisible(find.byKey(const Key('group-task-assignee')));
      await tester.tap(find.byKey(const Key('group-task-assignee')));
      await botsStep(tester, 3);
      expect(find.text('outsider'), findsNothing);
      await tester.tap(find.text('workbot').last);
      await botsStep(tester, 3);
      await tester.enterText(
        find.byKey(const Key('group-task-title')),
        'Keep draft',
      );
      await tester.pump();
      (g.state['room'] as Map)['revision'] = 2;
      (g.state['room'] as Map)['members'] = [];
      await tester.tap(find.byKey(const Key('group-task-submit')));
      await botsStep(tester, 8);
      expect(h.writes, isEmpty);
      expect(find.text('Keep draft'), findsOneWidget);
      expect(find.textContaining('Unavailable or changed.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      owner.close();
    },
  );

  testWidgets('held admission read plus account A-B-A does not write', (
    tester,
  ) async {
    final f = RoomContractFixture();
    final g = TaskAllocationGateway(f);
    final h = TaskAllocationHttp(f);
    final owner = roomContractOwner(g, h);
    await tester.pumpWidget(allocationApp(owner, g));
    await openAllocation(tester);
    await createDraft(tester);
    h.profilesHold = Completer<void>();
    await tester.tap(find.byKey(const Key('group-task-submit')));
    await botsStep(tester, 2);
    final lease = ConnectionMutationBarrier.begin([botsReviewConnection.id]);
    lease.release();
    h.profilesHold!.complete();
    await botsStep(tester, 8);
    expect(h.writes, isEmpty);
    await tester.pumpWidget(const SizedBox());
    owner.close();
  });

  testWidgets('lost verification is not success or a duplicate-create retry', (
    tester,
  ) async {
    final f = RoomContractFixture();
    final g = TaskAllocationGateway(f);
    final h = TaskAllocationHttp(f)..failVerification = true;
    final owner = roomContractOwner(g, h);
    await tester.pumpWidget(allocationApp(owner, g));
    await openAllocation(tester);
    await createDraft(tester);
    await tester.tap(find.byKey(const Key('group-task-submit')));
    await botsStep(tester, 8);
    expect(h.writes, hasLength(1));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is SelectableText &&
            (w.data?.contains('Saved and verified') ?? false),
      ),
      findsNothing,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('group-task-submit')))
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(const SizedBox());
    owner.close();
  });

  for (final interruption in ['background', 'dispose', 'source A-B-A']) {
    testWidgets('held task admission is fenced by $interruption', (
      tester,
    ) async {
      final f = RoomContractFixture();
      final g = TaskAllocationGateway(f);
      final h = TaskAllocationHttp(f);
      final owner = roomContractOwner(g, h);
      await tester.pumpWidget(allocationApp(owner, g));
      await openAllocation(tester);
      await createDraft(tester);
      h.profilesHold = Completer<void>();
      await tester.tap(find.byKey(const Key('group-task-submit')));
      await botsStep(tester, 2);
      RemoteWorkspaceOwner? second;
      if (interruption == 'background') {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      } else if (interruption == 'dispose') {
        await tester.pumpWidget(const SizedBox());
      } else {
        final other = TaskAllocationGateway(f);
        second = roomContractOwner(other, TaskAllocationHttp(f));
        await tester.pumpWidget(allocationApp(second, other));
        await botsStep(tester, 2);
        await tester.pumpWidget(allocationApp(owner, g));
      }
      h.profilesHold!.complete();
      await botsStep(tester, 8);
      expect(h.writes, isEmpty);
      await tester.pumpWidget(const SizedBox());
      owner.close();
      second?.close();
    });
  }

  testWidgets(
    'assignment requires advertised room provenance and never lists global tasks',
    (tester) async {
      final f = RoomContractFixture();
      final g = TaskAllocationGateway(f);
      (g.caps['features'] as List).remove(RoomObservationFeatures.kanban);
      final h = TaskAllocationHttp(f);
      final owner = roomContractOwner(g, h);
      await tester.pumpWidget(allocationApp(owner, g));
      await openAllocation(tester, assign: true);
      expect(h.writes, isEmpty);
      expect(h.boardReads, 0);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('group-task-submit')))
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
      owner.close();
    },
  );

  testWidgets('320 RTL 2x task controls stay reachable', (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final f = RoomContractFixture();
    final g = TaskAllocationGateway(f);
    final h = TaskAllocationHttp(f);
    final owner = roomContractOwner(g, h);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      allocationApp(owner, g, narrow: true, captureBoundary: boundary),
    );
    await openAllocation(tester);
    await createDraft(tester);
    const capture = String.fromEnvironment('TASK_ALLOCATION_CAPTURE');
    if (capture.isNotEmpty) {
      final bytes = await captureCacheWidget(
        tester,
        boundary,
        'task-allocation-rtl',
      );
      await tester.runAsync(() => File(capture).writeAsBytes(bytes));
    }
    await tester.ensureVisible(find.byKey(const Key('group-task-submit')));
    await tester.tap(find.byKey(const Key('group-task-submit')));
    await botsStep(tester, 8);
    expect(h.writes, hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    owner.close();
  });
}
