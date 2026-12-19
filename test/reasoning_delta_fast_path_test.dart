// More reasoning onto the already-open reply is a pure stream delta, like
// message.delta: the view may rebuild only that reply. The first reasoning
// chunk, reasoning.available and a reply with a thinking frame stay on the
// full path.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/voice_live_harness.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'verbose_mode': true}));

  late HarnessGateway gateway;
  late NgChatController chat;
  late List<String?> keys;

  void emit(String type, [Map<String, dynamic>? data]) => gateway.debugEmit(
    StreamEvent(type: type, data: data ?? const {}, sessionId: 'stored'),
  );

  Future<void> show(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    gateway = HarnessGateway(harnessNextGenConnection());
    chat = NgChatController(gateway, sessionId: 'stored')..runtimeId = 'stored';
    keys = [];
    chat.addListener(() => keys.add(chat.streamingDeltaOnlyItemKey));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nextGenTheme(Brightness.light, NextGenLook.instance),
        home: NgScope(
          connManager: ConnectionManager(prefs),
          gateway: gateway,
          connections: [gateway.connection],
          switchTo: (_) async {},
          addGateway: () async {},
          signOut: (_) async {},
          reload: () async {},
          signInAgain: () async {},
          child: Scaffold(
            body: NgChatView(
              chat: chat,
              onOpenSidebar: () {},
              onNewChat: () {},
            ),
          ),
        ),
      ),
    );
    await settleLive(tester);
  }

  Future<void> done(WidgetTester tester) async {
    await unmountLive(tester);
    chat.dispose();
    gateway.dispose();
  }

  NgAssistantItem reply() => chat.items.whereType<NgAssistantItem>().last;

  testWidgets('a later reasoning.delta notifies as a pure delta of the '
      'open reply', (tester) async {
    await show(tester);
    emit('message.start');
    await settleLive(tester);
    emit('reasoning.delta', {'text': 'Look'});
    await settleLive(tester);
    final key = reply().key;
    expect(keys.last, isNull, reason: 'the first chunk adds the section');
    keys.clear();
    emit('reasoning.delta', {'text': 'ing at'});
    emit('reasoning.delta', {'text': ' it'});
    await settleLive(tester);
    expect(keys, [key], reason: 'one coalesced pure-delta notification');
    expect(reply().reasoning, 'Looking at it');
    expect(reply().text, isEmpty);
    expect(reply().open, isTrue);
    keys.clear();
    // Text after reasoning starts the text: a full notification.
    emit('message.delta', {'text': 'Answer'});
    await settleLive(tester);
    expect(keys.last, isNull);
    keys.clear();
    // Mixed with a text delta in one frame it is still one reply's delta.
    emit('reasoning.delta', {'text': '.'});
    emit('message.delta', {'text': '!'});
    await settleLive(tester);
    expect(keys, [key]);
    expect(reply().reasoning, 'Looking at it.');
    expect(reply().text, 'Answer!');
    await done(tester);
  });

  testWidgets('reasoning.available and a thinking frame take the full path', (
    tester,
  ) async {
    await show(tester);
    emit('message.start');
    emit('reasoning.delta', {'text': 'One'});
    await settleLive(tester);
    keys.clear();
    emit('reasoning.available', {'text': ' two'});
    await settleLive(tester);
    expect(keys.last, isNull);
    keys.clear();
    emit('thinking.delta', {'text': 'Planning'});
    emit('reasoning.delta', {'text': ' three'});
    await settleLive(tester);
    expect(keys.last, isNull);
    expect(reply().reasoning, 'One two three');
    await done(tester);
  });
}
