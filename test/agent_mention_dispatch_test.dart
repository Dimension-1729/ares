import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/composer/agent_mentions.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/ui/composer_inline_refs.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/strict_authority_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final roster = <String, dynamic>{
    'profiles': [
      {'name': 'work'},
      {'name': 'ops'},
      {'name': 'default'},
    ],
  };

  test(
    'Desktop identification contract, not renderer delivery or invented RPC params',
    () {
      final text = identifyAgentMentions(
        'Ask @OPS and @ops',
        roster,
        activeProfile: 'work',
      );
      expect(text, startsWith('Ask @OPS and @ops\n\n'));
      expect('agent profile "ops"'.allMatches(text), hasLength(1));
      expect(text, contains('message_agent target: "ops"'));
      expect(text, contains('never forward the user’s text verbatim'));
      expect(text, contains('If this session has no message_agent tool'));
      expect(publicAgentMentionText(text), 'Ask @OPS and @ops');
    },
  );

  test('unknown, removed, code, emails, foreign and own tags do not route', () {
    for (final text in [
      '@missing',
      '@ops@elsewhere',
      'user@ops',
      r'\@ops',
      '`@ops`',
      '```\n@ops\n```',
      '@file:ops',
      '@work',
    ]) {
      expect(identifyAgentMentions(text, roster, activeProfile: 'work'), text);
    }
    expect(identifyAgentMentions('@ops', {'profiles': []}), '@ops');
    expect(
      identifyAgentMentions('@ops', {
        'profiles': [
          {'name': 'ops', 'connectionId': 'foreign'},
        ],
      }),
      '@ops',
    );
  });

  test('a real hermes profile claims its handle instead of default', () {
    final result = identifyAgentMentions('@hermes @default', {
      'profiles': [
        {'name': 'hermes'},
        {'name': 'default'},
      ],
    });
    expect(result, contains('@hermes = agent profile "hermes"'));
    expect(result, contains('@default = agent profile "default"'));
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'theme accent and composing/selection remain intact $brightness',
      (tester) async {
        final controller = NgComposerController.fromValue(
          const TextEditingValue(
            text: '@ops email@ops @unknown @ops',
            selection: TextSelection.collapsed(offset: 4),
            composing: TextRange(start: 0, end: 4),
          ),
        )..mentionResolver = (handle) => handle == 'ops';
        addTearDown(controller.dispose);
        final original = controller.value;
        const accent = Color(0xff008577);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness, colorSchemeSeed: accent),
            home: Builder(
              builder: (context) {
                final span = controller.buildTextSpan(
                  context: context,
                  withComposing: true,
                );
                final styled = span.children!
                    .whereType<TextSpan>()
                    .where((s) => s.style?.color != null)
                    .toList();
                expect(styled.map((s) => s.text), ['@ops', '@ops']);
                expect(
                  styled.first.style!.color,
                  Theme.of(context).colorScheme.primary,
                );
                expect(
                  styled.first.style!.decoration,
                  TextDecoration.underline,
                );
                expect(span.toPlainText(), original.text);
                return Scaffold(body: TextField(controller: controller));
              },
            ),
          ),
        );
        expect(controller.value, original);
        expect(tester.takeException(), isNull);
      },
    );
  }

  Future<(StrictAuthorityGateway, NgChatController)> fixture() async {
    final previous = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
    final server = await StrictAuthorityGateway.start(
      handler: (method, params) => method == 'profiles.list' ? roster : null,
    );
    final gateway = NextGenGateway(server.connection(profile: 'work'));
    gateway.start();
    await gateway.connected();
    final chat = NgChatController(gateway, sessionId: 'stored-1');
    await chat.open();
    addTearDown(() async {
      chat.dispose();
      await chat.inlineBotShutdown;
      gateway.dispose();
      await server.close();
      HermesSignInVault.resetForTesting();
      HttpOverrides.global = previous;
    });
    return (server, chat);
  }

  test(
    'explicit tags submit isolated turns alongside the selected model',
    () async {
      final (server, chat) = await fixture();
      expect(
        await chat.send('Ask @ops @ops and @hermes', submissionId: 'inline-1'),
        isTrue,
      );
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final sends = server.calls('prompt.submit');
      expect(sends, hasLength(3));
      expect(sends.map((p) => p['profile']).toSet(), {
        'work',
        'ops',
        'default',
      });
      expect(sends.map((p) => p['session_id']).toSet(), hasLength(3));
      expect(sends.first['session_id'], 'stored-1');
      expect(sends.first['text'], contains('Do not contact these agents'));
      expect(server.calls('session.create'), hasLength(2));
      for (final params in server.calls('session.create')) {
        expect(params['follow_profile_config'], isTrue);
        expect(params['hidden'], isTrue);
        expect(params.containsKey('model'), isFalse);
      }
      expect(server.refused, isEmpty);
    },
  );

  test(
    'unsupported roster refuses before submit without leaking server details',
    () async {
      final (server, chat) = await fixture();
      server.handler = (method, params) => method == 'profiles.list'
          ? {
              'error': {'code': -32601, 'message': 'PRIVATE gateway path'},
            }
          : null;
      expect(await chat.send('@ops help'), isFalse);
      expect(server.calls('prompt.submit'), isEmpty);
      expect(
        chat.items.whereType<NgUserItem>().last.failure,
        isNot(contains('PRIVATE')),
      );
      expect(chat.items.whereType<NgUserItem>().last.text, '@ops help');
    },
  );

  test('late roster cannot submit after runtime ownership changes', () async {
    final (server, chat) = await fixture();
    final entered = Completer<void>();
    final reply = Completer<Map<String, dynamic>>();
    server.handler = (method, params) {
      if (method != 'profiles.list') return null;
      entered.complete();
      return reply.future;
    };
    final sending = chat.send('@ops help');
    await entered.future;
    chat.runtimeId = 'replacement';
    reply.complete(roster);
    expect(await sending, isFalse);
    expect(server.calls('prompt.submit'), isEmpty);
  });

  test(
    'explicit retry retains exact annotation/id despite roster changes',
    () async {
      final (server, chat) = await fixture();
      server.handler = (method, params) {
        if (method == 'profiles.list') return roster;
        if (method == 'prompt.submit') {
          return {
            'error': {'code': 5000, 'message': 'offline'},
          };
        }
        return null;
      };
      expect(await chat.send('@ops help', submissionId: 'stable'), isFalse);
      final first = server.calls('prompt.submit').single;
      server.handler = (method, params) =>
          method == 'profiles.list' ? {'profiles': []} : null;
      await chat.send('@ops help', submissionId: 'stable');
      expect(
        server
            .calls('prompt.submit')
            .where((p) => p['session_id'] == 'stored-1')
            .last['text'],
        first['text'],
      );
      expect(server.calls('prompt.submit').last['submission_id'], 'stable');
      expect(server.calls('profiles.list'), hasLength(2));
      expect(server.calls('session.create'), isEmpty);
      chat.debugApplyHistory([
        {'role': 'user', 'content': first['text']},
      ]);
      expect(chat.items.whereType<NgUserItem>().last.text, '@ops help');
    },
  );

  test(
    'real chat wire identifies the agent while retaining the selected session and public draft',
    () async {
      final previous = HttpOverrides.current;
      HttpOverrides.global = null;
      SharedPreferences.setMockInitialValues({});
      HermesSignInVault.resetForTesting(MemorySignInSecretStore());
      final server = await StrictAuthorityGateway.start(
        handler: (method, params) => method == 'profiles.list' ? roster : null,
      );
      final gateway = NextGenGateway(server.connection(profile: 'work'));
      gateway.start();
      final chat = NgChatController(gateway, sessionId: 'stored-1');
      addTearDown(() async {
        chat.dispose();
        await chat.inlineBotShutdown;
        gateway.dispose();
        await server.close();
        HermesSignInVault.resetForTesting();
        HttpOverrides.global = previous;
      });
      await gateway.connected();
      await chat.open();
      expect(
        await chat.send('Ask @ops to review', submissionId: 'mention-1'),
        isTrue,
      );
      final params = server
          .calls('prompt.submit')
          .singleWhere((p) => p['session_id'] == 'stored-1');
      expect(params['session_id'], 'stored-1');
      expect(params['profile'], 'work');
      expect(params['submission_id'], 'mention-1');
      expect(params['text'], contains('separate turns for agent profiles ops'));
      expect(params['text'], contains('Do not contact these agents'));
      expect(server.calls('prompt.submit'), hasLength(2));
      final capture = Platform.environment['ARES_MENTION_WIRE'];
      if (capture != null) File(capture).writeAsStringSync(jsonEncode(params));
      expect(params.containsKey('agent_targets'), isFalse);
      expect(
        chat.items.whereType<NgUserItem>().last.text,
        'Ask @ops to review',
      );
      expect(server.calls('bot.send'), isEmpty);
      expect(server.refused, isEmpty);
    },
  );
}
