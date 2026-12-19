import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

class _Gateway extends BotsReviewGateway {
  final pending = <String, Completer<void>>{};
  final entered = <String, int>{};
  final rows = <Map<String, dynamic>>[
    {
      'seq': 1,
      'event_id': 'existing',
      'kind': 'message.member',
      'actor': {'id': 'm-work', 'kind': 'member'},
      'payload': {'text': 'Existing conversation'},
    },
  ];
  bool persistSend = true;
  bool refuseSend = false;
  String? acceptedId;

  @override
  Future<Map<String, dynamic>> handle(
    String method,
    Map<String, dynamic> params,
  ) async {
    entered.update(method, (n) => n + 1, ifAbsent: () => 1);
    final hold = pending[method];
    if (hold != null) await hold.future;
    if (method == 'groups.log') {
      calls.add(BotsReviewCall(method, Map.of(params)));
      final since = params['since_seq'] as int? ?? 0;
      final page = rows.where((row) => (row['seq'] as int) > since).toList();
      return {
        'result': {
          'events': page,
          'cursor': page.isEmpty ? since : page.last['seq'],
          'latest_seq': rows.last['seq'],
          'has_more': false,
        },
      };
    }
    if (method == 'groups.send') {
      if (refuseSend) {
        return {
          'error': {
            'code': 4123,
            'message': 'runtime_coordination_required',
            'data': {'admitted': false},
          },
        };
      }
      acceptedId = params['event_id'] as String;
      if (persistSend) appendAccepted(params['payload'] as Map);
    }
    return super.handle(method, params);
  }

  void appendAccepted(Map payload) => rows.add({
    'seq': rows.length + 1,
    'event_id': acceptedId,
    'kind': 'message.user',
    'actor': {'id': 'fixture-user', 'kind': 'user'},
    'payload': Map<String, dynamic>.from(payload),
  });

  void release() {
    for (final hold in pending.values) {
      if (!hold.isCompleted) hold.complete();
    }
    pending.clear();
  }
}

Widget _app(RemoteWorkspaceOwner owner, _Gateway gateway) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: BotRoomScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: RoomSummary.fromJson(gateway.rooms['room-ops']!),
  ),
);

Future<void> _send(WidgetTester tester) async {
  final input = find.byKey(const Key('room-message-input'));
  await tester.ensureVisible(input);
  await tester.enterText(input, 'Immediate accepted message');
  await tester.ensureVisible(find.byKey(const Key('room-send-button')));
  await tester.tap(find.byKey(const Key('room-send-button')));
  await botsStep(tester, 4);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('accepted messages stay distinct from identical older text', (
    tester,
  ) async {
    final gateway = _Gateway()..persistSend = false;
    gateway.rows.first['payload'] = {'text': 'Immediate accepted message'};
    final owner = botsReviewOwner(gateway);
    addTearDown(owner.close);
    await tester.pumpWidget(_app(owner, gateway));
    await botsShown(tester, find.byKey(const Key('room-message-input')));
    await _send(tester);
    expect(find.text('Immediate accepted message'), findsNWidgets(2));
    // A second accepted logical message has its own receipt even with the
    // exact same text. Neither one may borrow the older event's identity.
    await _send(tester);
    expect(find.text('Immediate accepted message'), findsNWidgets(3));
    expect(gateway.entered['groups.send'], 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('late optional details cannot delay a replacement room', (
    tester,
  ) async {
    final first = _Gateway()..pending['profiles.list'] = Completer<void>();
    final second = _Gateway();
    second.rows.first['payload'] = {'text': 'Replacement conversation'};
    final firstOwner = botsReviewOwner(first);
    final secondOwner = botsReviewOwner(second);
    addTearDown(() {
      first.release();
      firstOwner.close();
      secondOwner.close();
    });
    await tester.pumpWidget(_app(firstOwner, first));
    await botsStep(tester);
    expect(find.text('Existing conversation'), findsOneWidget);
    await tester.pumpWidget(_app(secondOwner, second));
    await botsStep(tester);
    expect(find.text('Replacement conversation'), findsOneWidget);
    first.release();
    await botsStep(tester);
    expect(find.text('Replacement conversation'), findsOneWidget);
    expect(find.text('Existing conversation'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'resume replaces held reads without admitting their stale result',
    (tester) async {
      final gateway = _Gateway()..pending['groups.state'] = Completer<void>();
      final owner = botsReviewOwner(gateway);
      addTearDown(() {
        gateway.release();
        owner.close();
      });
      await tester.pumpWidget(_app(owner, gateway));
      await botsStep(tester, 2);
      final old = gateway.pending.remove('groups.state')!;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 350));
      await botsStep(tester);
      expect(find.text('Existing conversation'), findsOneWidget);
      expect(gateway.entered['groups.state'], greaterThanOrEqualTo(2));
      old.complete();
      await botsStep(tester);
      expect(find.text('Existing conversation'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('unknown initial capability disables Send but not conversation', (
    tester,
  ) async {
    final gateway = _Gateway()
      ..pending['groups.capabilities'] = Completer<void>();
    final owner = botsReviewOwner(gateway);
    addTearDown(() {
      gateway.release();
      owner.close();
    });
    await tester.pumpWidget(_app(owner, gateway));
    await botsStep(tester);
    expect(find.text('Existing conversation'), findsOneWidget);
    await _send(tester);
    expect(gateway.entered['groups.send'], isNull);
    gateway.release();
    await botsStep(tester);
    await _send(tester);
    expect(gateway.entered['groups.send'], 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('rebound socket does not inherit a held old details flight', (
    tester,
  ) async {
    final first = _Gateway()
      ..pending['groups.capabilities'] = Completer<void>();
    final second = _Gateway();
    final dashboard = DashboardClient(
      host: '127.0.0.1',
      port: 9,
      username: 'fixture',
      password: 'fixture-password',
      gatewayProfile: 'work',
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );
    var socket = BotsReviewSocket(dashboard.baseUrl, first);
    final owner = RemoteWorkspaceOwner(
      connectionId: 'c-bots',
      expectedBaseUrl: dashboard.baseUrl,
      profile: 'work',
      dashboard: dashboard,
      connect: () async => socket,
      ownsSocket: (s) => identical(s, socket),
    );
    addTearDown(() {
      first.release();
      owner.close();
      dashboard.close();
    });
    await tester.pumpWidget(_app(owner, first));
    await botsStep(tester);
    expect(first.entered['groups.capabilities'], 1);
    socket = BotsReviewSocket(dashboard.baseUrl, second);
    await tester.pump(const Duration(seconds: 4));
    await botsStep(tester);
    expect(second.entered['groups.capabilities'], 1);
    await _send(tester);
    expect(second.entered['groups.send'], 1);
    first.release();
    await botsStep(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('new authority refreshes capabilities despite old held roster', (
    tester,
  ) async {
    final gateway = _Gateway()..pending['profiles.list'] = Completer<void>();
    final owner = botsReviewOwner(gateway);
    addTearDown(() {
      gateway.release();
      owner.close();
    });
    await tester.pumpWidget(_app(owner, gateway));
    await botsStep(tester);
    expect(gateway.entered['groups.capabilities'], 1);
    gateway.rooms['room-ops']!['authority_epoch'] = 2;
    gateway.roomMethods.remove('groups.send');
    await tester.pump(const Duration(seconds: 4));
    await botsStep(tester);
    expect(gateway.entered['groups.capabilities'], 2);
    await _send(tester);
    expect(gateway.entered['groups.send'], isNull);
    gateway.release();
    await botsStep(tester);
    await _send(tester);
    expect(gateway.entered['groups.send'], isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final optionalMethod in ['groups.capabilities', 'profiles.list']) {
    testWidgets('conversation opens while $optionalMethod is held', (
      tester,
    ) async {
      final gateway = _Gateway()..pending[optionalMethod] = Completer<void>();
      final owner = botsReviewOwner(gateway);
      addTearDown(() {
        gateway.release();
        owner.close();
      });
      await tester.pumpWidget(_app(owner, gateway));
      await botsStep(tester);
      expect(find.byKey(const Key('room-conversation-list')), findsOneWidget);
      expect(find.text('Existing conversation'), findsOneWidget);
      // More than the reported 60 seconds: an optional timeout must not gate UI.
      await tester.pump(const Duration(seconds: 65));
      await botsStep(tester);
      expect(find.byKey(const Key('room-conversation-list')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      gateway.release();
      await botsStep(tester, 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'poll during first held read does not supersede or duplicate it',
    (tester) async {
      final gateway = _Gateway()..pending['groups.state'] = Completer<void>();
      final owner = botsReviewOwner(gateway);
      addTearDown(() {
        gateway.release();
        owner.close();
      });
      await tester.pumpWidget(_app(owner, gateway));
      await botsStep(tester, 2);
      await tester.pump(const Duration(seconds: 4));
      await botsStep(tester, 2);
      expect(gateway.entered['groups.state'], 1);
      gateway.release();
      await botsStep(tester);
      expect(find.byKey(const Key('room-conversation-list')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'accepted send appears before held log and reconciles exactly once',
    (tester) async {
      final gateway = _Gateway()..persistSend = false;
      final owner = botsReviewOwner(gateway);
      addTearDown(() {
        gateway.release();
        owner.close();
      });
      await tester.pumpWidget(_app(owner, gateway));
      await botsShown(tester, find.byKey(const Key('room-message-input')));
      gateway.pending['groups.log'] = Completer<void>();
      await _send(tester);
      expect(gateway.acceptedId, isNotNull);
      expect(find.text('Immediate accepted message'), findsOneWidget);
      final input = tester.widget<TextField>(
        find.byKey(const Key('room-message-input')),
      );
      expect(input.controller!.text, isEmpty);
      // A successful but persistence-lagged read must retain the accepted bubble.
      gateway.release();
      await botsStep(tester);
      expect(find.text('Immediate accepted message'), findsOneWidget);
      gateway.appendAccepted({'text': 'Immediate accepted message'});
      await tester.pump(const Duration(seconds: 4));
      await botsStep(tester);
      expect(find.text('Immediate accepted message'), findsOneWidget);
      expect(gateway.entered['groups.send'], 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('refused send never manufactures an accepted timeline bubble', (
    tester,
  ) async {
    final gateway = _Gateway()..refuseSend = true;
    final owner = botsReviewOwner(gateway);
    addTearDown(owner.close);
    await tester.pumpWidget(_app(owner, gateway));
    await botsShown(tester, find.byKey(const Key('room-message-input')));
    await _send(tester);
    expect(find.byKey(const Key('room-send-error')), findsOneWidget);
    expect(
      find.text('Immediate accepted message'),
      findsOneWidget,
    ); // composer only
    final input = tester.widget<TextField>(
      find.byKey(const Key('room-message-input')),
    );
    expect(input.controller!.text, 'Immediate accepted message');
    expect(gateway.acceptedId, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
