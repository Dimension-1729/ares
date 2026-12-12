import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show FontLoader;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_conversation_widgets.dart';
import 'package:hermes_android/core/screens/kanban_board_screen.dart';
import 'package:hermes_android/core/widgets/group_conversation_options.dart';
import 'package:hermes_android/core/services/chat_kanban_dock.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_cache_capture.dart'
    show loadResponsiveCaptureFonts, captureCacheWidget;
import 'support/fake_kanban_source.dart';
import 'support/room_contract_fixture.dart';

Widget _app(
  RemoteWorkspaceOwner owner,
  RoomContractGateway gateway,
  List<BotChatPage> opened, {
  bool narrow = false,
  GlobalKey? boundary,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.dark, NextGenLook.instance).copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: const TextStyle(
          fontFamily: 'Geist',
          fontFamilyFallback: ['AresCaptureArabic'],
        ),
      ),
    ),
    textTheme: nextGenTheme(
      Brightness.dark,
      NextGenLook.instance,
    ).textTheme.apply(fontFamilyFallback: const ['AresCaptureArabic']),
  ),
  locale: narrow ? const Locale('ar') : const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(narrow ? 2 : 1),
      disableAnimations: true,
      viewInsets: EdgeInsets.only(bottom: narrow ? 200 : 0),
    ),
    child: Directionality(
      textDirection: narrow ? TextDirection.rtl : TextDirection.ltr,
      child: RepaintBoundary(key: boundary, child: child!),
    ),
  ),
  home: BotRoomScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: RoomSummary.fromJson(gateway.state['room'] as Map),
    openWorkingSession: (_, page) async {
      opened.add(page);
    },
  ),
);

Future<void> _ready(WidgetTester tester) async {
  await botsShown(
    tester,
    find.byKey(const ValueKey('room-working-agents-toggle')),
  );
  await botsStep(tester, 12);
}

Future<void> _expand(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('room-working-agents-toggle')));
  await botsStep(tester, 6);
}

Future<void> _tick(WidgetTester tester, [int seconds = 4]) async {
  await tester.pump(Duration(seconds: seconds));
  await botsStep(tester, 8);
}

Future<void> _close(WidgetTester tester, RemoteWorkspaceOwner owner) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await botsStep(tester, 2);
  owner.close();
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  const directory = String.fromEnvironment('ROOM_LINK_CAPTURE_DIR');
  if (directory.isEmpty) return;
  final bytes = await captureCacheWidget(tester, key, name);
  await tester.runAsync(() async {
    await Directory(directory).create(recursive: true);
    await File('$directory/$name.png').writeAsBytes(bytes);
  });
}

// UI-only sequence expansion of the captured native event shape.
class _LatestGateway extends RoomContractGateway {
  _LatestGateway(super.fixture);
  Completer<void>? logHold;
  bool failLog = false;
  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'groups.log') {
      final hold = logHold;
      if (hold != null) await hold.future;
      if (failLog) {
        return {
          'error': {'code': 500, 'message': 'read failed'},
        };
      }
    }
    return super.handle(method, params);
  }

  void messages(int count) {
    final template = (fixture.activeLog['events'] as List).first as Map;
    log = {
      'events': List.generate(
        count,
        (i) => {
          ...template,
          'seq': i + 1,
          'event_id': 'latest-test-${i + 1}',
          'kind': 'message.user',
          'payload': {'text': 'Conversation message ${i + 1}'},
        },
      ),
      'cursor': count,
      'latest_seq': count,
      'has_more': false,
    };
  }
}

ScrollController _transcript(WidgetTester tester) => tester
    .widget<ListView>(find.byKey(const Key('room-conversation-list')))
    .controller!;

List<int> _loadedSequences(WidgetTester tester) =>
    (tester
                .widget<ListView>(
                  find.byKey(const Key('room-conversation-list')),
                )
                .childrenDelegate
            as SliverChildListDelegate)
        .children
        .whereType<RoomConversationEvent>()
        .map((row) => row.event.seq)
        .toList();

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
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Latest button replaces an old window, fences polls and follows replies',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = RoomContractFixture();
      final gateway = _LatestGateway(f)..messages(400);
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      final boundary = GlobalKey();
      await tester.pumpWidget(_app(owner, gateway, [], boundary: boundary));
      await _ready(tester);
      final scroll = _transcript(tester);
      final latest = find.byKey(const Key('room-jump-to-latest'));
      expect(latest, findsNothing);
      scroll.jumpTo(scroll.position.maxScrollExtent - 350);
      await botsStep(tester, 3);
      expect(latest.hitTestable(), findsOneWidget);
      await _capture(tester, boundary, 'group-latest-scrolled-up');
      final offset = scroll.offset;
      gateway.messages(2000);
      await _tick(tester);
      expect(
        scroll.offset,
        offset,
      ); // Background refresh must not move the reader.
      expect(
        gateway.named('groups.log').last.params['since_seq'],
        lessThan(2000),
      );
      final hold = gateway.logHold = Completer<void>();
      await tester.tap(latest);
      await botsStep(tester, 3);
      expect(tester.widget<FilledButton>(latest).onPressed, isNull);
      expect(
        find.descendant(
          of: latest,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      final states = gateway.named('groups.state').length;
      await _tick(tester);
      expect(gateway.named('groups.state'), hasLength(states));
      await _capture(tester, boundary, 'group-latest-loading');
      gateway.logHold = null;
      hold.complete();
      await botsStep(tester, 16);
      expect(
        find
            .byKey(const ValueKey('room-conversation-event-2000'))
            .hitTestable(),
        findsOneWidget,
      );
      expect(scroll.position.extentAfter, lessThan(1));
      expect(latest, findsNothing);
      gateway.messages(2001);
      await _tick(tester);
      expect(
        find
            .byKey(const ValueKey('room-conversation-event-2001'))
            .hitTestable(),
        findsOneWidget,
      );
      expect(scroll.position.extentAfter, lessThan(1));
      expect(gateway.named('groups.send'), isEmpty);
      expect(gateway.named('groups.continue'), isEmpty);
      expect(gateway.named('session.resume'), isEmpty);
      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'Latest read failure preserves history and background completion is discarded',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = _LatestGateway(f)..messages(400);
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      await tester.pumpWidget(_app(owner, gateway, []));
      await _ready(tester);
      final scroll = _transcript(tester);
      scroll.jumpTo(scroll.position.maxScrollExtent - 350);
      await botsStep(tester, 3);
      final latest = find.byKey(const Key('room-jump-to-latest'));
      gateway.failLog = true;
      await tester.tap(latest);
      await botsStep(tester, 10);
      expect(latest.hitTestable(), findsOneWidget);
      expect(tester.widget<FilledButton>(latest).onPressed, isNotNull);
      expect(_loadedSequences(tester).last, 400);
      gateway.failLog = false;
      gateway.messages(2000);
      final hold = gateway.logHold = Completer<void>();
      await tester.tap(latest);
      await botsStep(tester, 3);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      gateway.logHold = null;
      hold.complete();
      await botsStep(tester, 10);
      expect(_loadedSequences(tester), isNot(contains(2000)));
      expect(_loadedSequences(tester).last, 400);
      await _close(tester, owner);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Latest supersedes older reads and source A-B-A cannot publish a late tail',
    (tester) async {
      final f = RoomContractFixture();
      final a = _LatestGateway(f)..messages(400);
      final b = _LatestGateway(f)..messages(40);
      final ownerA = roomContractOwner(a, RoomContractHttp(f));
      final ownerB = roomContractOwner(b, RoomContractHttp(f));
      await tester.pumpWidget(_app(ownerA, a, []));
      await _ready(tester);
      final scroll = _transcript(tester);
      scroll.jumpTo(0);
      await botsStep(tester, 4);
      final old = a.logHold = Completer<void>();
      await tester.tap(find.byKey(const Key('room-load-older')));
      await botsStep(tester, 3);
      a.logHold = null;
      a.messages(900);
      await tester.tap(find.byKey(const Key('room-jump-to-latest')));
      await botsStep(tester, 16);
      expect(_loadedSequences(tester).last, 900);
      old.complete();
      await botsStep(tester, 8);
      expect(_loadedSequences(tester).last, 900);
      expect(scroll.position.extentAfter, lessThan(1));

      scroll.jumpTo(0);
      await botsStep(tester, 3);
      final late = a.logHold = Completer<void>();
      await tester.tap(find.byKey(const Key('room-jump-to-latest')));
      await botsStep(tester, 3);
      await tester.pumpWidget(_app(ownerB, b, []));
      await _ready(tester);
      a.logHold = null;
      a.messages(80);
      await tester.pumpWidget(_app(ownerA, a, []));
      await _ready(tester);
      expect(_loadedSequences(tester).last, 80);
      a.messages(3000);
      // Hold legitimate new-owner polls separately from the obsolete read.
      final currentPoll = a.logHold = Completer<void>();
      late.complete();
      await botsStep(tester, 10);
      expect(_loadedSequences(tester).last, 80);
      // A detached screen also discards its pending explicit read.
      scroll.jumpTo(0);
      await botsStep(tester, 3);
      final detached = a.logHold = Completer<void>();
      await tester.tap(find.byKey(const Key('room-jump-to-latest')));
      await botsStep(tester, 3);
      await _close(tester, ownerA);
      a.logHold = null;
      detached.complete();
      currentPoll.complete();
      await botsStep(tester, 8);
      ownerB.close();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Latest account mutation discards pending tail without actions', (
    tester,
  ) async {
    final f = RoomContractFixture();
    final gateway = _LatestGateway(f)..messages(400);
    final owner = roomContractOwner(gateway, RoomContractHttp(f));
    await tester.pumpWidget(_app(owner, gateway, []));
    await _ready(tester);
    _transcript(tester).jumpTo(0);
    await botsStep(tester, 3);
    gateway.messages(2000);
    final hold = gateway.logHold = Completer<void>();
    await tester.tap(find.byKey(const Key('room-jump-to-latest')));
    await botsStep(tester, 3);
    final lease = ConnectionMutationBarrier.begin([botsReviewConnection.id]);
    addTearDown(lease.release);
    gateway.logHold = null;
    hold.complete();
    await botsStep(tester, 8);
    expect(_loadedSequences(tester).last, 400);
    expect(gateway.named('groups.send'), isEmpty);
    expect(gateway.named('groups.continue'), isEmpty);
    expect(tester.takeException(), isNull);
    await _close(tester, owner);
  });

  testWidgets('Latest stays above expanded activity and keyboard at RTL 2x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final f = RoomContractFixture();
    final gateway = _LatestGateway(f)..messages(400);
    final owner = roomContractOwner(gateway, RoomContractHttp(f));
    final boundary = GlobalKey();
    await tester.pumpWidget(
      _app(owner, gateway, [], narrow: true, boundary: boundary),
    );
    await _ready(tester);
    await _expand(tester);
    final beforeFloating = tester.getRect(
      find.byKey(const Key('room-conversation-list')),
    );
    final scroll = _transcript(tester);
    scroll.jumpTo(0);
    await botsStep(tester, 4);
    final latest = find.byKey(const Key('room-jump-to-latest'));
    expect(latest.hitTestable(), findsOneWidget);
    final bounds = tester.getRect(latest);
    final transcript = tester.getRect(
      find.byKey(const Key('room-conversation-list')),
    );
    expect(bounds.left, greaterThanOrEqualTo(transcript.left));
    expect(bounds.right, lessThanOrEqualTo(transcript.right));
    // The pill floats inside the message viewport, without a separate bar.
    expect(
      transcript,
      beforeFloating,
      reason: 'Showing Latest must not reserve a footer bar',
    );
    expect(transcript.bottom - bounds.bottom, closeTo(8, 1));
    expect(transcript.height, greaterThan(40));
    expect(bounds.top, greaterThanOrEqualTo(transcript.top));
    expect(bounds.bottom, lessThanOrEqualTo(transcript.bottom));
    expect(
      find.ancestor(
        of: latest,
        matching: find.byKey(const Key('room-transcript-overlay')),
      ),
      findsOneWidget,
    );
    final activity = tester.getRect(
      find.byKey(const Key('room-working-agents-panel')),
    );
    expect(bounds.bottom, lessThanOrEqualTo(activity.top));
    await _capture(tester, boundary, 'group-latest-rtl-2x-keyboard-expanded');
    await tester.tap(latest);
    await botsStep(tester, 16);
    expect(scroll.position.extentAfter, lessThan(1));
    expect(tester.takeException(), isNull);
    await _close(tester, owner);
  });

  testWidgets(
    'all working agents update without chat messages and fit the expanded panel',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = RoomContractFixture();
      final gateway = RoomContractGateway(fixture);
      final owner = roomContractOwner(gateway, RoomContractHttp(fixture));
      final boundary = GlobalKey();
      await tester.pumpWidget(_app(owner, gateway, [], boundary: boundary));
      await _ready(tester);
      await _expand(tester);
      expect(
        find.byKey(const ValueKey('room-working-agent-one')),
        findsOneWidget,
      );

      // UI edge-case data derived from the captured native shape: do not claim
      // these synthetic parallel task rows are a fresh native-admission proof.
      (gateway.state['driver_status'] as Map)['member_activity'] = [
        {...fixture.row, 'status': 'idle'},
        fixture.row,
        {'member_id': 'two', 'status': 'running', 'tool': 'terminal'},
      ];
      final previousLog = cloneRoomJson(gateway.log);
      await _tick(tester);
      expect(gateway.log, previousLog);
      final viewport = tester.getRect(
        find
            .ancestor(
              of: find.byKey(const Key('room-working-agents-panel')),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      );
      for (final member in ['one', 'two']) {
        final row = find.byKey(ValueKey('room-working-agent-$member'));
        expect(row, findsOneWidget);
        final bounds = tester.getRect(row);
        expect(bounds.top, greaterThanOrEqualTo(viewport.top));
        expect(bounds.bottom, lessThanOrEqualTo(viewport.bottom));
      }
      await _capture(tester, boundary, 'group-all-working');
      expect(tester.takeException(), isNull);
      await _close(tester, owner);
    },
  );

  testWidgets('persisted idle filter applies before group details are opened', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      GroupConversationOptions.hideIdlePreferenceKey: true,
    });
    final fixture = RoomContractFixture();
    final gateway = RoomContractGateway(fixture)
      ..state = fixture.settled
      ..log = fixture.settledLog;
    // UI pass edge case derived from the actual native terminal DTO. The
    // recorded successful reply itself is not being claimed as a native pass.
    for (final raw in gateway.log['events'] as List) {
      if (raw['kind'] == 'turn.settled') {
        (raw['payload'] as Map)['passed'] = true;
        (raw['payload'] as Map)['message_event_id'] = null;
      }
    }
    final events = RoomLog.fromJson(gateway.log).events;
    final idle = events.where(isGroupIdleEvent).toList();
    expect(
      idle,
      isNotEmpty,
      reason: 'The UI regression needs a typed pass-shaped terminal event',
    );
    final owner = roomContractOwner(gateway, RoomContractHttp(fixture));
    await tester.pumpWidget(_app(owner, gateway, []));
    await _ready(tester);
    expect(find.byType(GroupConversationOptions), findsNothing);
    for (final event in idle) {
      expect(
        find.byKey(ValueKey('room-conversation-event-${event.seq}')),
        findsNothing,
      );
    }
    expect(find.byType(RoomConversationEvent), findsWidgets);
    expect(tester.takeException(), isNull);
    await _close(tester, owner);
  });

  test(
    'frozen serialization contains actual native/session/card provenance',
    () {
      final f = RoomContractFixture();
      expect(
        f.data['source_commit'],
        '2a125e4b84848e4a35034fc3e7db94ac70fafffe',
      );
      final read = RoomReadResult.fromJson(f.active);
      final caps = RoomCapabilities.fromJson(f.capabilities);
      final member = read.room.members.firstWhere(
        (member) => member.memberId == f.memberId,
      );
      final ref = currentRoomMemberSession(
        room: read.room,
        driver: read.driverStatus,
        capabilities: caps,
        member: member,
      )!;
      expect(ref.sessionId, f.sessionId);
      expect(ref.profile, f.profile);
      expect(ref.executionGeneration, f.row['execution_generation']);
      expect(ref.taskId, f.row['task_id']);
      expect(
        KanbanBoardSnapshot.fromJson(
          f.board,
        ).allTasks.singleWhere((task) => task.id == f.taskId).sessionId,
        f.sessionId,
      );
      expect(read.kanbanReferences.cards.single.taskId, f.taskId);
      expect(
        RoomReadResult.fromJson(f.settled).driverStatus?.observation?.status,
        RoomObservationStatus.settled,
      );
    },
  );

  testWidgets(
    'actual RoomScreen opens only the authorized current native session',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f);
      final http = RoomContractHttp(f);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];
      final boundary = GlobalKey();
      await tester.pumpWidget(_app(owner, gateway, opened, boundary: boundary));
      await _ready(tester);
      await _expand(tester);
      await _capture(tester, boundary, 'room-native-links');
      await tester.tap(find.byKey(ValueKey('room-open-agent-${f.memberId}')));
      await botsStep(tester, 12);
      expect(opened, hasLength(1));
      expect(opened.single.storedId, f.sessionId);
      expect(opened.single.profile, f.profile);
      expect(opened.single.connection, same(botsReviewConnection));
      expect(opened.single.reportActivity, isFalse);
      expect(gateway.named('session.resume'), hasLength(1));
      expect(gateway.publishedStates.length, greaterThanOrEqualTo(3));
      expect(gateway.named('groups.send'), isEmpty);
      expect(gateway.named('session.list'), isEmpty);
      expect(find.textContaining('PRIVATE_'), findsNothing);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'normal session read denial never falls back to a canonical chat',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f)..denySession = true;
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      final opened = <BotChatPage>[];
      await tester.pumpWidget(_app(owner, gateway, opened));
      await _ready(tester);
      await _expand(tester);
      await tester.tap(find.byKey(ValueKey('room-open-agent-${f.memberId}')));
      await botsStep(tester, 10);
      expect(opened, isEmpty);
      expect(gateway.named('session.resume'), hasLength(1));
      expect(gateway.named('session.list'), isEmpty);
      expect(find.textContaining('PRIVATE_SESSION_DENIED'), findsNothing);
      await _close(tester, owner);
    },
  );

  for (final mismatch in ['sibling', 'foreign-profile', 'missing-profile']) {
    testWidgets('$mismatch authorized receipt cannot open the room chat', (
      tester,
    ) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f);
      final bad = f.resume;
      if (mismatch == 'sibling') {
        bad['stored_session_id'] = 'wrong-sibling-session';
      }
      if (mismatch == 'foreign-profile') {
        (bad['info'] as Map)['profile_name'] = 'foreign';
      }
      if (mismatch == 'missing-profile') {
        (bad['info'] as Map).remove('profile_name');
      }
      gateway.resumeOverride = bad;
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      final opened = <BotChatPage>[];
      await tester.pumpWidget(_app(owner, gateway, opened));
      await _ready(tester);
      await _expand(tester);
      await tester.tap(find.byKey(ValueKey('room-open-agent-${f.memberId}')));
      await botsStep(tester, 10);
      expect(opened, isEmpty);
      expect(gateway.named('session.resume'), hasLength(1));
      await _close(tester, owner);
    });
  }

  testWidgets(
    'native serialized approval stays waiting and navigable without acting on it',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f)
        ..state = cloneRoomJson(f.data['approval']);
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      final opened = <BotChatPage>[];
      await tester.pumpWidget(_app(owner, gateway, opened));
      await _ready(tester);
      expect(find.byKey(const Key('room-execution-waiting')), findsOneWidget);
      await _expand(tester);
      await tester.tap(find.byKey(ValueKey('room-open-agent-${f.memberId}')));
      await botsStep(tester, 10);
      expect(opened, hasLength(1));
      expect(find.byKey(const Key('room-execution-waiting')), findsOneWidget);
      expect(gateway.named('groups.approve'), isEmpty);
      expect(gateway.named('groups.send'), isEmpty);
      expect(gateway.named('groups.continue'), isEmpty);
      await _close(tester, owner);
    },
  );

  for (final mutation in [
    'missing',
    'generation',
    'foreign',
    'peer',
    'unsupported',
  ]) {
    testWidgets('$mutation reference cannot reuse a displayed session target', (
      tester,
    ) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f);
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      final opened = <BotChatPage>[];
      await tester.pumpWidget(_app(owner, gateway, opened));
      await _ready(tester);
      await _expand(tester);
      final rowFinder = find.byKey(ValueKey('room-open-agent-${f.memberId}'));
      final oldTap = tester.widget<InkWell>(rowFinder).onTap!;
      final row =
          (gateway.state['driver_status'] as Map)['member_activity'][0] as Map;
      switch (mutation) {
        case 'missing':
          row.remove('session_id');
        case 'generation':
          row['execution_generation'] =
              (row['execution_generation'] as int) + 1;
        case 'foreign':
          row['session_profile'] = 'foreign';
        case 'peer':
          final members = (gateway.state['room'] as Map)['members'] as List;
          (members.firstWhere((member) => member['member_id'] == f.memberId)
              as Map)['target'] = {
            'kind': 'peer',
            'profile': f.profile,
            'installation_id': 'peer-installation',
          };
        case 'unsupported':
          (gateway.caps['features'] as List).remove(
            RoomObservationFeatures.navigation,
          );
      }
      // Dispatch the cached gesture as well as checking live UI: every pointer
      // action preflights the newest authoritative task/generation and caps.
      oldTap();
      await botsStep(tester, 12);
      expect(opened, isEmpty);
      expect(gateway.named('session.resume'), isEmpty);
      await _close(tester, owner);
    });
  }

  testWidgets('owner replacement fences a late authorized resume', (
    tester,
  ) async {
    final f = RoomContractFixture();
    final first = RoomContractGateway(f);
    final held = first.resumeHold = Completer<Map<String, dynamic>>();
    final owner = roomContractOwner(first, RoomContractHttp(f));
    final opened = <BotChatPage>[];
    await tester.pumpWidget(_app(owner, first, opened));
    await _ready(tester);
    await _expand(tester);
    await tester.tap(find.byKey(ValueKey('room-open-agent-${f.memberId}')));
    await botsStep(tester, 8);
    expect(first.named('session.resume'), hasLength(1));
    final second = RoomContractGateway(f);
    final replacement = roomContractOwner(second, RoomContractHttp(f));
    await tester.pumpWidget(_app(replacement, second, opened));
    await _ready(tester);
    held.complete({'result': f.resume});
    await botsStep(tester, 8);
    expect(opened, isEmpty);
    expect(second.named('session.resume'), isEmpty);
    owner.close();
    await _close(tester, replacement);
  });

  testWidgets(
    'production REST adapter renders only exact linked cards and updates/reopens',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f)
        ..state = f.settled
        ..log = f.settledLog;
      final http = RoomContractHttp(f);
      final owner = roomContractOwner(gateway, http);
      final linked = f.cards.singleWhere((card) => card['id'] == f.taskId);
      final unrelated = f.cards.singleWhere((card) => card['id'] != f.taskId);
      await tester.pumpWidget(_app(owner, gateway, []));
      await _ready(tester);
      expect(
        find.text(linked['title'] as String),
        findsOneWidget,
        reason:
            'HTTP ${http.requests.map((r) => r.url)}; UI ${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data)}',
      );
      expect(find.text(unrelated['title'] as String), findsNothing);
      expect(http.boardReads, greaterThan(0));
      expect(
        http.requests.where((request) => request.url.path.endsWith('/boards')),
        isEmpty,
      );
      await tester.tap(find.byKey(const ValueKey('ng-dock-kanban')));
      await botsStep(tester, 4);
      http.status('running');
      await _tick(tester, 16);
      expect(find.textContaining('Running'), findsWidgets);
      http.status('done');
      await _tick(tester, 16);
      expect(find.textContaining('Done'), findsWidgets);
      http.status('ready');
      await _tick(tester, 16);
      expect(
        find.text(linked['title'] as String),
        findsOneWidget,
        reason:
            'HTTP ${http.requests.map((r) => r.url)}; UI ${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data)}',
      );
      expect(find.text(unrelated['title'] as String), findsNothing);
      expect(gateway.named('groups.continue'), isEmpty);
      await _close(tester, owner);
      final reads = http.boardReads;
      await _tick(tester, 30);
      expect(http.boardReads, reads);
    },
  );

  for (final mode in ['null', 'absent', 'empty']) {
    testWidgets(
      'room task metadata $mode is distinct and never discovers global cards',
      (tester) async {
        final f = RoomContractFixture();
        final gateway = RoomContractGateway(f);
        if (mode == 'null') gateway.state['kanban_tasks'] = null;
        if (mode == 'absent') gateway.state.remove('kanban_tasks');
        if (mode == 'empty') gateway.state['kanban_tasks'] = [];
        final http = RoomContractHttp(f);
        final owner = roomContractOwner(gateway, http);
        await tester.pumpWidget(_app(owner, gateway, []));
        await _ready(tester);
        final key = switch (mode) {
          'null' => 'room-kanban-failed',
          'absent' => 'room-kanban-unavailable',
          _ => 'room-kanban-empty',
        };
        expect(find.byKey(ValueKey(key)), findsOneWidget);
        expect(http.boardReads, 0);
        await _close(tester, owner);
      },
    );
  }

  testWidgets(
    'advertised observation overrides contradictory legacy settled events',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f)
        ..state = f.settled
        ..log = f.settledLog;
      (gateway.state['driver_status'] as Map)['observation'] = {
        'status': 'unknown',
        'reason_code': 'PRIVATE_REASON',
        'event_seq': 0,
      };
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      await tester.pumpWidget(_app(owner, gateway, []));
      await _ready(tester);
      expect(find.textContaining('PRIVATE_REASON'), findsNothing);
      expect(find.text('No runnable turns'), findsNothing);
      expect(
        find.byKey(const ValueKey('room-execution-unknown')),
        findsWidgets,
      );
      await _close(tester, owner);
    },
  );

  testWidgets('task tap opens the correct board/card with a room-only filter', (
    tester,
  ) async {
    final f = RoomContractFixture();
    final gateway = RoomContractGateway(f);
    final owner = roomContractOwner(gateway, RoomContractHttp(f));
    await tester.pumpWidget(_app(owner, gateway, []));
    await _ready(tester);
    await tester.tap(find.byKey(const ValueKey('ng-dock-kanban')));
    await botsStep(tester, 4);
    await tester.tap(find.byKey(ValueKey('kanban-dock-card-${f.taskId}')));
    await botsShown(tester, find.byType(KanbanBoardScreen));
    final screen = tester.widget<KanbanBoardScreen>(
      find.byType(KanbanBoardScreen),
    );
    expect(screen.owner, same(owner));
    expect(screen.initialBoard, f.boardName);
    expect(screen.initialCardId, f.taskId);
    expect(screen.initialCardFilter, {f.taskId});
    await _close(tester, owner);
  });

  testWidgets(
    'account transition fences a late session read and room task polling',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f);
      final hold = gateway.resumeHold = Completer<Map<String, dynamic>>();
      final http = RoomContractHttp(f);
      final owner = roomContractOwner(gateway, http);
      final opened = <BotChatPage>[];
      await tester.pumpWidget(_app(owner, gateway, opened));
      await _ready(tester);
      await _expand(tester);
      await tester.tap(find.byKey(ValueKey('room-open-agent-${f.memberId}')));
      await botsStep(tester, 8);
      expect(gateway.named('session.resume'), hasLength(1));
      final lease = ConnectionMutationBarrier.begin([botsReviewConnection.id]);
      addTearDown(lease.release);
      hold.complete({'result': f.resume});
      await botsStep(tester, 8);
      expect(opened, isEmpty);
      final reads = http.boardReads;
      await _tick(tester, 20);
      expect(http.boardReads, reads);
      await _close(tester, owner);
    },
  );

  testWidgets(
    'foreground/resume owns one task poller and withdrawn links clear it',
    (tester) async {
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f);
      final http = RoomContractHttp(f);
      final owner = roomContractOwner(gateway, http);
      await tester.pumpWidget(_app(owner, gateway, []));
      await _ready(tester);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await botsStep(tester, 4);
      final reads = http.boardReads;
      await _tick(tester, 32);
      expect(http.boardReads, reads);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await botsStep(tester, 12);
      expect(http.boardReads, greaterThan(reads));
      gateway.state['kanban_tasks'] = null;
      await _tick(tester);
      expect(find.byKey(const ValueKey('room-kanban-failed')), findsOneWidget);
      final stopped = http.boardReads;
      await _tick(tester, 32);
      expect(http.boardReads, stopped);
      await _close(tester, owner);
    },
  );

  test(
    'multiple boards keep exact identities, one stream each, and no title/session inference',
    () async {
      final f = RoomContractFixture();
      final source = FakeKanbanSource(current: 'unrelated');
      final linked = f.cards.singleWhere((card) => card['id'] == f.taskId);
      final other = f.cards.singleWhere((card) => card['id'] != f.taskId)
        ..['title'] = linked['title']
        ..['session_id'] = f.sessionId;
      source.put(f.boardName, linked);
      source.put(f.boardName, other);
      source.put('ops', cloneRoomJson(linked));
      final dock = ChatKanbanDockController(
        connectionId: 'fixture-room',
        profile: 'work',
        onlyLinkedCards: true,
        openSource: () => source..closed = false,
      );
      addTearDown(dock.dispose);
      dock.replaceLinkedCards([
        ChatKanbanSeed(taskId: f.taskId, board: f.boardName),
        ChatKanbanSeed(taskId: f.taskId, board: 'ops'),
      ]);
      dock.attach();
      await dock.refresh();
      expect(dock.cards.map((card) => (card.board, card.id)).toSet(), {
        (f.boardName, f.taskId),
        ('ops', f.taskId),
      });
      expect(source.watching, {f.boardName, 'ops'});
      expect(source.requests, isNot(contains('boards')));
      expect(
        source.requests.where((request) => request.startsWith('watch:')),
        hasLength(2),
      );
      dock.replaceLinkedCards([ChatKanbanSeed(taskId: f.taskId, board: 'ops')]);
      await dock.refresh();
      expect(source.watching, {'ops'});
      expect(dock.cards.single.board, 'ops');
      expect(dock.linkedIdsForBoard('ops'), {f.taskId});
      dock.detach();
      expect(source.watching, isEmpty);
    },
  );

  test(
    'new generation and partial session tuples fail closed without cached links',
    () {
      final f = RoomContractFixture();
      for (final field in [
        'session_id',
        'session_profile',
        'task_id',
        'execution_generation',
      ]) {
        final state = f.active;
        ((state['driver_status'] as Map)['member_activity'][0] as Map).remove(
          field,
        );
        final read = RoomReadResult.fromJson(state);
        final member = read.room.members.firstWhere(
          (member) => member.memberId == f.memberId,
        );
        expect(
          currentRoomMemberSession(
            room: read.room,
            driver: read.driverStatus,
            capabilities: RoomCapabilities.fromJson(f.capabilities),
            member: member,
          ),
          isNull,
        );
      }
      for (final board in ['../default', ' Default', 'default/', 'DEFAULT']) {
        expect(
          RoomKanbanReferences.parse({
            'kanban_tasks': [
              {'board': board, 'task_id': f.taskId},
            ],
          }).status,
          RoomKanbanReferenceStatus.failed,
        );
      }
    },
  );

  testWidgets(
    '320px RTL 2x actual roster and task dock keep composer controls reachable',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final f = RoomContractFixture();
      final gateway = RoomContractGateway(f);
      final owner = roomContractOwner(gateway, RoomContractHttp(f));
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(owner, gateway, [], narrow: true, boundary: key),
      );
      await _ready(tester);
      await _expand(tester);
      expect(
        find.byKey(const Key('room-attach-button')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('room-send-button')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      const directory = String.fromEnvironment('ROOM_LINK_CAPTURE_DIR');
      if (directory.isNotEmpty) {
        final bytes = await captureCacheWidget(
          tester,
          key,
          'room-native-links-rtl',
        );
        await tester.runAsync(() async {
          await Directory(directory).create(recursive: true);
          await File(
            '$directory/room-native-links-rtl.png',
          ).writeAsBytes(bytes);
        });
      }
      await _close(tester, owner);
    },
  );
}
