import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_settings_screen.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/turn_notification_service.dart';
import 'package:hermes_android/core/services/notification_prefs.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/brand.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/main_page.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/nextgen/ui/sessions_sidebar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/recording_turn_notification_sink.dart';
import 'support/room_contract_fixture.dart';
import 'support/discover_responsive_capture.dart';

// UI-only mutable navigation double using captured room DTOs. This does not
// claim native admission proof for the renamed/duplicated test rooms.
class _Rooms extends RoomContractGateway {
  _Rooms(super.fixture);
  Completer<void>? hold;
  final requested = <String>[];
  final logReads = <String>[];
  Map<String, dynamic> room(String id) => {
    ...cloneRoomJson(fixture.active['room']),
    'room_id': id,
    'name': 'Group $id',
  };
  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'groups.list') {
      return {
        'result': {
          'rooms': [room('A'), room('B')],
        },
      };
    }
    if (method == 'groups.state') {
      final id = params['room_id'] as String;
      requested.add(id);
      final snapshot = {...fixture.active, 'room': room(id)};
      final pending = hold;
      if (pending != null) await pending.future;
      return {'result': snapshot};
    }
    if (method == 'groups.log') {
      final id = params['room_id'];
      logReads.add(id as String);
      final template = (fixture.activeLog['events'] as List).first as Map;
      final snapshot = {
        'events': [
          {
            ...template,
            'seq': 1,
            'kind': 'message.user',
            'payload': {'text': 'Visible discussion $id'},
          },
        ],
        'cursor': 1,
        'latest_seq': 1,
        'has_more': false,
      };
      final pending = hold;
      if (pending != null) await pending.future;
      return {'result': snapshot};
    }
    return super.handle(method, params);
  }
}

class _Gateway extends NextGenGateway {
  _Gateway(this.rooms)
    : super(
        botsReviewConnection.copyWith(singleLogin: true),
        dashboard: DashboardClient.fromConnection(
          botsReviewConnection,
          httpClient: MockClient(
            (r) async => http.Response(
              jsonEncode(
                r.url.path.endsWith('/sessions')
                    ? {
                        'sessions': [
                          {
                            'id': 'plain',
                            'title': 'Ordinary chat',
                            'source': 'cli',
                            'message_count': 2,
                            'started_at': 1750000000,
                            'last_active': 1750000000,
                          },
                        ],
                      }
                    : r.url.path.endsWith('/messages')
                    ? {'messages': []}
                    : {'model': 'fixture'},
              ),
              200,
              headers: {'set-cookie': 'hermes_session_at=ui-fixture'},
            ),
          ),
        ),
      ) {
    roomSocket = BotsReviewSocket(dashboard.baseUrl, rooms);
    roomOwner = RemoteWorkspaceOwner(
      connectionId: connection.id,
      expectedBaseUrl: dashboard.baseUrl,
      profile: connection.gatewayProfile,
      dashboard: dashboard,
      connect: () async => roomSocket,
      ownsSocket: (s) => identical(s, roomSocket),
    );
  }
  final _Rooms rooms;
  final methods = <String>[];
  late BotsReviewSocket roomSocket;
  late RemoteWorkspaceOwner roomOwner;
  void replaceOwner() {
    roomOwner = RemoteWorkspaceOwner(
      connectionId: connection.id,
      expectedBaseUrl: dashboard.baseUrl,
      profile: connection.gatewayProfile,
      dashboard: dashboard,
      connect: () async => roomSocket,
      ownsSocket: (s) => identical(s, roomSocket),
    );
    notifyListeners();
  }

  @override
  RemoteWorkspaceOwner get workspace => roomOwner;
  @override
  WsClient? get socket => roomSocket;
  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);
  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => roomSocket;
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    methods.add(method);
    return {};
  }
}

class _Harness {
  final boundary = GlobalKey();
  final navigator = GlobalKey<NavigatorState>();
  late SharedPreferences prefs;
  late _Gateway gateway;
  Future<void> mount(WidgetTester t, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    prefs = await SharedPreferences.getInstance();
    gateway = _Gateway(_Rooms(RoomContractFixture()));
    await render(t);
    await botsStep(t);
  }

  Future<void> render(WidgetTester t) => t.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (_, child) => NgLocalizationScope(
        child: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [gateway.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: RepaintBoundary(key: boundary, child: child!),
        ),
      ),
      home: const NgMainPage(coldStart: false),
    ),
  );
  NgSessionsSidebar sidebar(WidgetTester t) =>
      t.widget(find.byType(NgSessionsSidebar));
  Future<void> chats(WidgetTester t) async {
    if (find.byKey(const Key('ng-session-search')).evaluate().isEmpty) {
      final roomButton = find.byKey(const Key('room-open-chats'));
      await t.tap(
        roomButton.evaluate().isNotEmpty
            ? roomButton
            : find.byKey(const Key('ng-sidebar-button')),
      );
      await botsStep(t);
    }
  }

  Future<void> select(WidgetTester t, String id) async {
    await chats(t);
    // Tap the actual row: this exercises NgMainPage's wired callback.
    final row = find
        .descendant(
          of: find.byType(NgSessionsSidebar),
          matching: find.text('Group $id'),
        )
        .hitTestable();
    await botsShown(t, row);
    await t.tap(row);
    await botsStep(t);
  }

  Future<void> capture(WidgetTester t, String name) async {
    const dir = String.fromEnvironment('INLINE_ROOM_CAPTURE_DIR');
    if (dir.isEmpty) return;
    final bytes = await captureResponsiveWidget(t, boundary, name);
    await t.runAsync(() async {
      await Directory(dir).create(recursive: true);
      await File('$dir/$name.png').writeAsBytes(bytes);
    });
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    gateway.roomOwner.close();
    gateway.dispose();
    await botsStep(t, 2);
    t.view.reset();
  }
}

void main() {
  testWidgets('New chat from a group leaves hidden ordinary alerts intact', (
    t,
  ) async {
    final sink = RecordingTurnNotificationSink()..permissionResult = true;
    final service = TurnNotificationService(sink: sink);
    await service.ensureInitialized();
    TurnNotificationService.debugShared = service;
    addTearDown(() => TurnNotificationService.debugShared = null);
    notificationPrefs.value = NotificationPrefs.defaults;
    final h = _Harness();
    await h.mount(t, const Size(393, 852));
    await h.chats(t);
    final ordinary = h.sidebar(t).model.sessions.single;
    h.sidebar(t).onOpen(ordinary);
    await botsStep(t);
    await h.select(t, 'A');
    h.gateway.debugRequest(
      GatewayServerRequest.forTesting(
        id: 'hidden-before-new-chat',
        method: 'clarify',
        params: {'session_id': 'plain', 'question': 'Keep this draft?'},
        respond: (_) => fail('New chat must not answer the hidden chat'),
      ),
    );
    await botsStep(t);
    final alert = sink.shown.single;
    await h.chats(t);
    h.sidebar(t).onNewChat();
    await botsStep(t);
    expect(find.byType(BotRoomScreen), findsNothing);
    expect(
      sink.cancelled,
      isNot(contains(alert.id)),
      reason: 'Creating another chat does not view the hidden ordinary chat',
    );
    await h.close(t);
  });

  testWidgets(
    'group visibility does not suppress or dismiss hidden ordinary chat alerts',
    (t) async {
      final sink = RecordingTurnNotificationSink()..permissionResult = true;
      final service = TurnNotificationService(sink: sink);
      await service.ensureInitialized();
      TurnNotificationService.debugShared = service;
      addTearDown(() => TurnNotificationService.debugShared = null);
      notificationPrefs.value = NotificationPrefs.defaults;
      final h = _Harness();
      await h.mount(t, const Size(393, 852));
      await h.chats(t);
      final ordinary = h.sidebar(t).model.sessions.single;
      h.sidebar(t).onOpen(ordinary);
      await botsStep(t);
      await h.select(t, 'A');
      h.gateway.debugRequest(
        GatewayServerRequest.forTesting(
          id: 'hidden-plain-question',
          method: 'clarify',
          params: {'session_id': 'plain', 'question': 'Keep this draft?'},
          respond: (_) => fail('viewing a group must not answer a plain chat'),
        ),
      );
      await botsStep(t);
      expect(
        sink.shown.where((n) => n.title == 'Hermes has a question'),
        hasLength(1),
      );
      final alert = sink.shown.single;
      expect(sink.cancelled, isNot(contains(alert.id)));
      await h.chats(t);
      h.sidebar(t).onOpen(ordinary);
      await botsStep(t);
      expect(sink.cancelled, contains(alert.id));
      await h.close(t);
    },
  );

  testWidgets('Agents surface hands its selected group back to main pane', (
    t,
  ) async {
    final h = _Harness();
    await h.mount(t, const Size(393, 852));
    await h.chats(t);
    h.sidebar(t).onDestination(NgDestination.agents);
    await botsStep(t);
    expect(find.byType(BotsScreen), findsOneWidget);
    expect(h.navigator.currentState!.canPop(), isTrue);
    t.widget<BotsScreen>(find.byType(BotsScreen)).onOpenRoom!(
      RoomSummary.fromJson(h.gateway.rooms.room('A')),
      initialBanner: 'Created group',
    );
    await botsStep(t);
    expect(find.byType(BotsScreen), findsNothing);
    expect(find.byType(BotRoomScreen), findsOneWidget);
    expect(find.text('Created group'), findsOneWidget);
    expect(h.navigator.currentState!.canPop(), isFalse);
    await h.close(t);
  });
  testWidgets(
    'settings disband result clears inline selection, not the main route',
    (t) async {
      final h = _Harness();
      await h.mount(t, const Size(393, 852));
      await h.select(t, 'A');
      await t.tap(find.byKey(const Key('room-settings-button')));
      await botsStep(t);
      expect(find.byType(RoomSettingsScreen), findsOneWidget);
      // UI result boundary; action wire admission is covered separately.
      h.navigator.currentState!.pop(
        RoomSettingsResult(
          room: RoomSummary.fromJson(h.gateway.rooms.room('A')),
          disbanded: true,
        ),
      );
      await botsStep(t);
      expect(find.byType(NgBrandLanding), findsOneWidget);
      expect(find.byType(BotRoomScreen), findsNothing);
      expect(h.navigator.currentState!.canPop(), isFalse);
      await h.select(t, 'B');
      expect(
        find.text('Visible discussion B', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Visible discussion A', findRichText: true),
        findsNothing,
      );
      await h.close(t);
    },
  );
  testWidgets(
    'same-gateway source replacement clears messages and disposes old poller',
    (t) async {
      final h = _Harness();
      await h.mount(t, const Size(393, 852));
      await h.select(t, 'A');
      final oldOwner = h.gateway.roomOwner;
      final hold = h.gateway.rooms.hold = Completer<void>();
      await t.pump(const Duration(seconds: 4));
      h.gateway.replaceOwner();
      await t.pump();
      expect(find.byType(BotRoomScreen), findsNothing);
      expect(
        find.text('Visible discussion A', findRichText: true),
        findsNothing,
      );
      hold.complete();
      h.gateway.rooms.hold = null;
      await botsStep(t);
      final reads = h.gateway.rooms.logReads.length;
      await t.pump(const Duration(seconds: 10));
      await botsStep(t);
      expect(h.gateway.rooms.logReads.length, reads);
      expect(find.byType(NgBrandLanding), findsOneWidget);
      oldOwner.close();
      await h.select(t, 'B');
      expect(
        find.text('Visible discussion B', findRichText: true),
        findsOneWidget,
      );
      await h.close(t);
    },
  );
  testWidgets(
    'gateway A-B-A replacement never restores an old room selection',
    (t) async {
      final h = _Harness();
      await h.mount(t, const Size(1280, 800));
      await h.select(t, 'A');
      final old = h.gateway;
      final hold = old.rooms.hold = Completer<void>();
      await t.pump(const Duration(seconds: 4));
      h.gateway = _Gateway(_Rooms(RoomContractFixture()));
      await h.render(t);
      await botsStep(t);
      expect(find.byType(BotRoomScreen), findsNothing);
      expect(
        find.text('Visible discussion A', findRichText: true),
        findsNothing,
      );
      final other = h.gateway;
      h.gateway = old;
      await h.render(t);
      hold.complete();
      old.rooms.hold = null;
      await botsStep(t);
      expect(find.byType(BotRoomScreen), findsNothing);
      expect(
        find.text('Visible discussion A', findRichText: true),
        findsNothing,
      );
      other.roomOwner.close();
      other.dispose();
      await h.close(t);
    },
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    nextGenSidebarAgentsEnabled.value = true;
  });
  for (final size in [const Size(393, 852), const Size(1280, 800)]) {
    testWidgets(
      'room shares main navigation at $size and preserves ordinary draft',
      (t) async {
        await t.runAsync(loadResponsiveCaptureFonts);
        final h = _Harness();
        await h.mount(t, size);
        await h.chats(t);
        final ordinary = h.sidebar(t).model.sessions.single;
        h.sidebar(t).onOpen(ordinary);
        await botsStep(t);
        final chat = t.widget<NgChatView>(find.byType(NgChatView)).chat;
        final input = find.byKey(const Key('ng-composer-field'));
        expect(input, findsOneWidget);
        await t.enterText(input, 'Unsent ordinary draft');
        await h.select(t, 'A');
        expect(h.navigator.currentState!.canPop(), isFalse);
        expect(find.byType(BotRoomScreen), findsOneWidget);
        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(AppBar), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
        expect(
          find.text('Visible discussion A', findRichText: true),
          findsOneWidget,
        );
        expect(chat.draftOwnerCurrent, isTrue);
        final roomState = t.state(find.byType(BotRoomScreen));
        await h.select(t, 'A');
        expect(t.state(find.byType(BotRoomScreen)), same(roomState));
        expect(
          h.gateway.methods.where(
            (m) => const {
              'session.close',
              'agent.stop',
              'session.stop',
            }.contains(m),
          ),
          isEmpty,
        );
        expect(
          h.gateway.rooms.calls.where((c) => c.method == 'groups.stop'),
          isEmpty,
        );
        await h.capture(
          t,
          size.width < 600 ? 'inline-room-phone' : 'inline-room-wide',
        );
        await h.chats(t);
        final model = h.sidebar(t).model;
        model.markUnread(ordinary);
        await h.select(t, 'B');
        expect(model.isUnread(model.sessions.single), isTrue);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
        ]) {
          t.binding.handleAppLifecycleStateChanged(state);
        }
        await botsStep(t, 2);
        for (final state in [
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          t.binding.handleAppLifecycleStateChanged(state);
        }
        await botsStep(t);
        expect(model.currentId, isNull);
        expect(model.isUnread(model.sessions.single), isTrue);
        expect(
          find.text('Visible discussion A', findRichText: true),
          findsNothing,
        );
        expect(
          find.text('Visible discussion B', findRichText: true),
          findsOneWidget,
        );
        await h.chats(t);
        final sidebar = h.sidebar(t);
        expect(sidebar.currentSessionId, isNull);
        sidebar.onOpen(ordinary);
        await botsStep(t);
        expect(find.byType(BotRoomScreen), findsNothing);
        expect(t.widget<NgChatView>(find.byType(NgChatView)).chat, same(chat));
        expect(
          t.widget<TextField>(input).controller!.text,
          'Unsent ordinary draft',
        );
        expect(h.navigator.currentState!.canPop(), isFalse);
        await h.close(t);
      },
    );
  }
  testWidgets('A-B-A late results cannot resurrect discarded room content', (
    t,
  ) async {
    final h = _Harness();
    await h.mount(t, const Size(393, 852));
    await h.select(t, 'A');
    final hold = h.gateway.rooms.hold = Completer<void>();
    await h.select(t, 'B');
    expect(find.text('Visible discussion A', findRichText: true), findsNothing);
    await h.select(t, 'A');
    expect(find.text('Visible discussion B', findRichText: true), findsNothing);
    h.gateway.rooms.hold = null;
    hold.complete();
    await botsStep(t, 16);
    expect(
      find.text('Visible discussion A', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Visible discussion B', findRichText: true), findsNothing);
    await h.close(t);
  });
  testWidgets(
    'account invalidation removes visible room before held reads finish',
    (t) async {
      final h = _Harness();
      await h.mount(t, const Size(393, 852));
      await h.select(t, 'A');
      final hold = h.gateway.rooms.hold = Completer<void>();
      await t.pump(const Duration(seconds: 4));
      final lease = ConnectionMutationBarrier.begin([h.gateway.connection.id]);
      await t.pump();
      expect(find.byType(BotRoomScreen), findsNothing);
      expect(
        find.text('Visible discussion A', findRichText: true),
        findsNothing,
      );
      expect(find.byType(NgBrandLanding), findsOneWidget);
      hold.complete();
      await botsStep(t);
      expect(
        find.text('Visible discussion A', findRichText: true),
        findsNothing,
      );
      lease.release();
      await h.close(t);
    },
  );
}
