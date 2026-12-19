import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/hermes_sign_in.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/data/shared_chat_bridge.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/shared_chat_bridge_fixture.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final Directory root;
  @override
  Future<String?> getApplicationSupportPath() async => root.path;
  @override
  Future<String?> getTemporaryPath() async => root.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides? previous;
  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    HermesSignInVault.resetForTesting(MemorySignInSecretStore());
  });
  tearDown(() {
    HttpOverrides.global = previous;
    HermesSignInVault.resetForTesting();
  });

  test(
    'opaque page cursor is forwarded verbatim; authoritative job identities dedupe, unknown anchors do not float',
    () async {
      final f = SharedBridgeFixture()
        ..published = true
        ..paginate = true;
      await f.start();
      addTearDown(f.close);
      expect(
        f.server
            .calls('chat.bridge.list')
            .any((p) => p['cursor'] == SharedBridgeFixture.opaqueCursor),
        isTrue,
      );
      expect(f.chat.inlineBotTurns, hasLength(2));
      expect(f.chat.transcriptItems.whereType<NgInlineBotItem>(), hasLength(1));
      final main = f.chat.inlineBotTurns.firstWhere(
        (entry) => entry.sharedJob!.id == f.completed['job_id'],
      );
      final controller = main.chat;
      await f.chat.reloadSharedBots();
      expect(identical(main.chat, controller), isTrue);
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('prompt.submit'), isEmpty);
    },
  );

  test(
    'a paged refresh reads the profile roster once, not once per page',
    () async {
      final f = SharedBridgeFixture()
        ..published = true
        ..paginate = true;
      await f.start();
      addTearDown(f.close);
      // setSharedBotsVisible starts an unawaited initial refresh. Drain it
      // before measuring this deliberate reload so their calls do not overlap.
      await f.chat.reloadSharedBots();
      final listsBefore = f.server.calls('chat.bridge.list').length;
      final rostersBefore = f.server.calls('profiles.list').length;
      await f.chat.reloadSharedBots();
      // Two pages (first page, then the opaque cursor) in this one refresh.
      expect(f.server.calls('chat.bridge.list').length - listsBefore, 2);
      expect(f.server.calls('profiles.list').length - rostersBefore, 1);
      expect(f.chat.inlineBotTurns, hasLength(2));
    },
  );

  test(
    'pre-admission Cancel uses exact job revision then reads it back; it never cancels the parent or submits a child',
    () async {
      final f = SharedBridgeFixture()..waiting = true;
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      expect(
        await f.chat.send(
          '@ops TAGGED_CURRENT_REQUEST',
          submissionId: 'tagged',
        ),
        isTrue,
      );
      final entry = f.chat.inlineBotTurns.single;
      expect(await f.chat.holdSharedBotTurn(entry), isTrue);
      expect(
        f.server.calls('chat.bridge.hold').single['expected_job_revision'],
        0,
      );
      expect(
        f.server.calls('chat.bridge.get').last['job_id'],
        entry.sharedJob!.id,
      );
      expect(entry.phase, 'held_user');
      expect(entry.chat, isNull);
      expect(f.server.calls('session.interrupt'), isEmpty);
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('prompt.submit'), hasLength(1));
    },
  );

  test(
    'simulated queued answer physical guard cannot revive after source focus A→B→A',
    () async {
      final f = SharedBridgeFixture()..published = true;
      await f.start();
      addTearDown(f.close);
      final child = f.chat.inlineBotTurns.single.chat!;
      f.server.requestApproval(f.child, 'queued-approval');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final original = child.request!;
      final gate = Completer<void>();
      late Future<void> pending;
      var wrote = false;
      final raw = GatewayServerRequest.synthetic(
        id: original.request.id,
        method: 'approval',
        params: original.request.params,
        respond: (_) => false,
        respondGuarded: (_, owns) {
          pending = gate.future.then((_) {
            if (owns()) wrote = true;
          });
          return true;
        },
      );
      child.request = NgInputRequest.parse(NgServerRequest(raw));
      expect(child.answerApproval('once', expected: child.request), isTrue);
      final resumesBefore = f.server
          .calls('session.resume')
          .where((p) => p['session_id'] == f.child)
          .length;
      child.running =
          true; // an active native turn remains parked on its approval
      f.chat.setSharedBotsVisible(false);
      f.chat.setSharedBotsVisible(true);
      gate.complete();
      await pending;
      for (
        var i = 0;
        i < 50 &&
            f.server
                    .calls('session.resume')
                    .where((p) => p['session_id'] == f.child)
                    .length ==
                resumesBefore;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(
        f.server
            .calls('session.resume')
            .where((p) => p['session_id'] == f.child)
            .length,
        greaterThan(resumesBefore),
      );
      expect(identical(f.chat.inlineBotTurns.single.chat, child), isTrue);
      expect(f.server.calls('prompt.submit'), isEmpty);
      expect(f.server.calls('session.create'), isEmpty);
      expect(wrote, isFalse);
      expect(f.server.calls('approval.respond'), isEmpty);
    },
  );

  test(
    'unconfirmed stage WAL without a server job restores held, not paid; corrupt original-mode journal never falls back',
    () async {
      final f = SharedBridgeFixture()..incompatibleStage = true;
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      expect(
        await f.chat.send(
          '@ops TAGGED_CURRENT_REQUEST',
          submissionId: 'tagged',
        ),
        isTrue,
      );
      await f.closeDevice();
      f.published = false;
      await f.device();
      expect(f.chat.inlineBotTurns.single.phase, 'held_unknown');
      expect(f.chat.inlineBotTurns.single.chat, isNull);
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().singleWhere(
        (key) => key.startsWith('ares.shared-bots.intent.v1.'),
      );
      await prefs.setString(key, '{broken');
      await f.closeDevice();
      await f.device();
      await f.chat.chooseBotTurnMode(NgBotTurnMode.legacyLocal);
      expect(
        await f.chat.send(
          '@ops TAGGED_CURRENT_REQUEST',
          submissionId: 'tagged',
        ),
        isFalse,
      );
      expect(f.server.calls('session.create'), isEmpty);
      expect(f.server.calls('prompt.submit'), hasLength(1));
      expect(f.server.calls('chat.bridge.stage'), hasLength(1));
    },
  );

  test(
    'plain image send does not require shared-bot support on an old host',
    () async {
      final root = await Directory.systemTemp.createTemp('ares-plain-image-');
      final paths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(root);
      addTearDown(() async {
        PathProviderPlatform.instance = paths;
        await root.delete(recursive: true);
      });
      final frame = (bridgeWire['frames'] as List).firstWhere(
        (frame) =>
            frame['method'] == 'chat.bridge.attachment' &&
            base64Decode(
                  frame['response']['result']['value']['content_base64']
                      as String,
                ).length ==
                69,
      );
      final bytes = base64Decode(
        frame['response']['result']['value']['content_base64'] as String,
      );
      final file = await File('${root.path}/plain.png').writeAsBytes(bytes);
      final draft = AttachmentDraft(
        id: 'plain',
        cachedPath: file.path,
        name: 'plain.png',
        byteLength: bytes.length,
        mediaType: 'image/png',
        kind: AttachmentDraftKind.image,
        sanitized: true,
      );
      final fixture = SharedBridgeFixture();
      await fixture.start();
      addTearDown(fixture.close);
      await fixture.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      fixture.oldHost = true;
      fixture.enabled = false;
      expect(
        await fixture.chat.send(
          'Describe this image',
          attachments: [draft],
          composerImageText: 'Describe this image',
          submissionId: 'ordinary-image',
        ),
        isTrue,
        reason: 'A normal image is not a request to run a shared bot turn.',
      );
      expect(fixture.server.calls('image.attach_bytes'), hasLength(1));
      expect(fixture.server.calls('prompt.submit'), hasLength(1));
      expect(fixture.server.calls('chat.bridge.stage'), isEmpty);
      expect(fixture.server.calls('session.create'), isEmpty);
      expect(fixture.chat.inlineBotTurns, isEmpty);
      expect(
        await fixture.chat.send(
          '@ops describe this image',
          attachments: [draft],
          composerImageText: '@ops describe this image',
          submissionId: 'explicit-shared-image',
        ),
        isFalse,
      );
      expect(fixture.server.calls('image.attach_bytes'), hasLength(1));
      expect(fixture.server.calls('prompt.submit'), hasLength(1));
      expect(fixture.server.calls('session.create'), isEmpty);
      expect(
        fixture.chat.items.whereType<NgUserItem>().last.failure,
        contains('compatible server update'),
      );
    },
  );

  test(
    'source photo stages the ORIGINAL prepared-image wire submission, not its composer logical id; disabled sharing blocks upload first',
    () async {
      final root = await Directory.systemTemp.createTemp('ares-shared-image-');
      final paths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(root);
      addTearDown(() async {
        PathProviderPlatform.instance = paths;
        await root.delete(recursive: true);
      });
      final frame = (bridgeWire['frames'] as List).firstWhere(
        (f) =>
            f['method'] == 'chat.bridge.attachment' &&
            base64Decode(
                  f['response']['result']['value']['content_base64'] as String,
                ).length ==
                69,
      );
      final data = base64Decode(
        frame['response']['result']['value']['content_base64'] as String,
      );
      Future<AttachmentDraft> image(String name) async {
        final file = await File('${root.path}/$name.png').writeAsBytes(data);
        return AttachmentDraft(
          id: name,
          cachedPath: file.path,
          name: '$name.png',
          byteLength: data.length,
          mediaType: 'image/png',
          kind: AttachmentDraftKind.image,
          sanitized: true,
        );
      }

      final f = SharedBridgeFixture();
      await f.start();
      addTearDown(f.close);
      await f.chat.chooseBotTurnMode(NgBotTurnMode.serverShared);
      f.enabled = false;
      expect(
        await f.chat.send(
          '@ops photo with disabled sharing',
          attachments: [await image('disabled')],
          submissionId: 'disabled-photo',
        ),
        isFalse,
      );
      expect(f.server.calls('image.attach_bytes'), isEmpty);
      expect(f.server.calls('prompt.submit'), isEmpty);
      f.enabled = true;
      expect(
        await f.chat.send(
          '@ops photo',
          attachments: [await image('enabled')],
          submissionId: 'photo-logical',
          composerImageText: '@ops photo',
        ),
        isTrue,
        reason:
            'failure=${f.chat.items.whereType<NgUserItem>().last.failure} calls=${f.server.frames.map((f) => '${f.method}:${f.refusal}').toList()}',
      );
      final wireId = f.server.calls('prompt.submit').single['submission_id'];
      expect(wireId, isA<String>());
      expect(wireId, isNot('photo-logical'));
      expect(
        f.server.calls('chat.bridge.stage').single['source_submission_id'],
        wireId,
      );
      expect(f.server.calls('image.attach_bytes'), hasLength(1));
      expect(f.server.calls('session.create'), isEmpty);
      // This fixture deliberately returns the recorded *other* source receipt;
      // exact source correlation refuses it instead of inventing a child link.
      expect(
        f.chat.inlineBotTurns
            .where((entry) => entry.submission == 'photo-logical')
            .single
            .phase,
        'held_unknown',
      );
    },
  );
}
