// Protocol fixture counters, not real inference. Real HTTP/ticket/WS and native UI.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/core/composer/generation_speed.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/generation_speed_fixture_gateway.dart';
import 'support/pump_chat_updates.dart';

void main() {
  testWidgets(
    'serialized Python producer reaches native context header over actual WS; replay and account fences',
    (tester) async {
      // This test exercises the context meter header speed readout and
      // breakdown toggle, so opt into context-usage (hidden by default, #519).
      SharedPreferences.setMockInitialValues({
        'composer_status_hidden_v1': [
          'cache-hit-rate',
          'running-timer',
          'session-timer',
          'tokens-per-second',
        ],
      });
      mockChatImageRecovery();
      final oldHttp = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = oldHttp);
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final payload =
          jsonDecode(
                File(
                  'test/fixtures/generation_speed_producer.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final liveFixture =
          jsonDecode(
                File(
                  'test/fixtures/generation_live_producer.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final before = liveFixture['before_completion'] as Map<String, dynamic>;
      final after = liveFixture['after_completion'] as Map<String, dynamic>;
      final live = before['usage']['generation_speed']['live'] as Map;
      final currentLabel =
          'Current ${generationRateLabel(live['sample']['output_tokens'] / live['sample']['duration_s'])}';
      final watermark =
          liveFixture['binding_stats']['generation_speed']
              as Map<String, dynamic>;
      final peer = await tester.runAsync(
        () => GenerationSpeedFixtureGateway.start(
          ready: {
            'generation_speed_stats': true,
            'generation_speed_live': true,
          },
          handler: (method, _) => method == 'session.stats'
              ? <String, dynamic>{'generation_speed': watermark}
              : null,
          http: (request) => (
            200,
            request.uri.path.endsWith('/messages')
                ? {'data': <Object>[]}
                : <String, dynamic>{},
          ),
        ),
      );
      final gateway = NextGenGateway(peer!.connection(id: 'speed-loopback'));
      await tester.runAsync(() async {
        gateway.start();
        await gateway.connected();
      });
      final chat = NgChatController(gateway, sessionId: 'session-speed');
      await tester.runAsync(chat.open);
      expect(chat.error, isNull);
      expect(chat.runtimeId, 'session-speed');
      expect(peer.calls('session.resume'), isNotEmpty);
      expect(peer.refused, isEmpty);
      final manager = ConnectionManager(await SharedPreferences.getInstance());
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NgScope(
            connManager: manager,
            gateway: gateway,
            connections: [gateway.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: NgChatView(chat: chat),
          ),
        ),
      );
      Future<void> deliver(
        Map<String, dynamic> data, {
        String sid = 'session-speed',
      }) async {
        await tester.runAsync(() async {
          peer.emit('session.usage', sessionId: sid, payload: data);
          await Future<void>.delayed(const Duration(milliseconds: 30));
        });
        await tester.pump();
      }

      await deliver(payload, sid: 'foreign-sibling');
      expect(find.text('Last 30.0 tok/s'), findsNothing);
      await deliver(payload);
      expect(find.text('Last 30.0 tok/s'), findsOneWidget);
      // This capture came from real numeric phone HTTP SSE -> SDK -> Hermes ->
      // authenticated public Python WS while its backend was still blocked.
      // Here the native widget receives that before-terminal frame over HTTP/WS.
      await deliver(before);
      expect(
        gateway.readyFrame?['params']['payload']['generation_speed_live'],
        isTrue,
      );
      expect(
        peer.calls('session.stats'),
        isNotEmpty,
        reason: 'ready=${gateway.readyFrame}; refused=${peer.refused}',
      );
      expect(peer.refused, isEmpty);
      expect(
        GenerationSpeed.fromJson(before['usage']['generation_speed'])!.live,
        isNotNull,
      );
      expect(find.text(currentLabel), findsOneWidget);
      await deliver(before);
      expect(find.text(currentLabel), findsOneWidget);
      await deliver(after);
      expect(find.text(currentLabel), findsNothing);
      expect(find.text('Last 30.0 tok/s'), findsOneWidget);
      await deliver(before); // an ended generation cannot be revived
      expect(find.text(currentLabel), findsNothing);
      final nextCall = jsonDecode(jsonEncode(before)) as Map<String, dynamic>;
      final nextLive = nextCall['usage']['generation_speed']['live'] as Map;
      nextLive['generation'] = live['generation'] + 1;
      nextLive['call_id'] = 'next-numeric-fixture';
      await deliver(nextCall);
      expect(find.text(currentLabel), findsOneWidget);
      await deliver(
        after,
      ); // terminal from the old call cannot clear the new one
      expect(find.text(currentLabel), findsOneWidget);
      final nextEnd = jsonDecode(jsonEncode(nextCall)) as Map<String, dynamic>;
      final ended = nextEnd['usage']['generation_speed']['live'] as Map;
      ended['sequence'] = nextLive['sequence'] + 1;
      ended['closed'] = true;
      ended['sample'] = null;
      await deliver(nextEnd);
      expect(find.text('Last 30.0 tok/s'), findsOneWidget);
      // The breakdown starts folded; open, fold and re-open it via the
      // toggle to exercise it before asserting stats.
      expect(find.text('Session avg · 20.0 tok/s'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('composer-context-breakdown-toggle')),
      );
      await tester.pump();
      expect(find.text('Session avg · 20.0 tok/s'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('composer-context-breakdown-toggle')),
      );
      await tester.pump();
      expect(find.text('Session avg · 20.0 tok/s'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('composer-context-breakdown-toggle')),
      );
      await tester.pump();
      expect(find.text('Session avg · 20.0 tok/s'), findsOneWidget);
      expect(
        find.text('openai / fixture-model-a · 10.0 tok/s'),
        findsOneWidget,
      );
      // Duplicate snapshots replace, never add. Older snapshots cannot roll back.
      await deliver(payload);
      expect(find.textContaining('2 measured calls'), findsOneWidget);
      final older = jsonDecode(jsonEncode(payload)) as Map<String, dynamic>;
      (older['usage'] as Map)['generation_speed']['revision'] = 1;
      (older['usage'] as Map)['generation_speed']['latest']['output_tokens'] =
          999;
      await deliver(older);
      expect(find.text('Last 30.0 tok/s'), findsOneWidget);
      final lease = ConnectionMutationBarrier.begin([gateway.connection.id]);
      await tester.pump();
      await deliver(payload);
      expect(find.text('Last 30.0 tok/s'), findsNothing);
      lease.release();
      await deliver(payload);
      expect(find.text('Last 30.0 tok/s'), findsNothing);
      // Only an authoritative post-transaction owner binding re-enables reads.
      gateway.bindRuntime('post-transaction-runtime', 'session-speed');
      await tester.pump();
      await deliver(payload, sid: 'post-transaction-runtime');
      expect(find.text('Last 30.0 tok/s'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      chat.dispose();
      gateway.dispose();
      await tester.runAsync(peer.close);
      await tester.pump();
    },
  );
}
