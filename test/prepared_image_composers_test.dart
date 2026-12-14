import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/prepared_image_store.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'normal_gateway_alias_handoff_wire_test.dart' show widgetUntil;
import 'support/pump_chat_updates.dart';
import 'support/strict_nextgen_gateway.dart';
import 'support/released_temp_dir.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.dir);
  final Directory dir;
  @override
  Future<String?> getApplicationSupportPath() async => dir.path;
  @override
  Future<String?> getTemporaryPath() async => dir.path;
}

final _connection = SavedConnection(
  id: 'image-test',
  label: 'fixture',
  host: '127.0.0.1',
  port: 8642,
  apiKey: 'fixture',
  dashboardProxied: true,
  dashboardPortOverride: 8642,
);

class _Ng extends NextGenGateway {
  _Ng(super.connection);
  @override
  bool get sessionAuthority => true;
  @override
  NgConnectionState get state =>
      const NgConnectionState(NgConnectionPhase.connected);
  final prompts = <Map>[];

  /// On an authority gateway the call goes through the client's guard and
  /// the strict contract check, as the real socket does.
  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) => sessionAuthority
      ? strictCall(this, method, params, _answer)
      : _answer(method, params);

  Future<Map<String, dynamic>> _answer(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'prompt.submit') {
      prompts.add(Map.of(params));
      return {'submission_id': params['submission_id'], 'status': 'started'};
    }
    if (method == 'image.attach_bytes') {
      return {'attached': true, 'path': '/new/path', 'mime': 'image/png'};
    }
    return {};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PathProviderPlatform old;
  late HttpOverrides? overrides;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('composer-wire-');
    old = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(root);
    overrides = HttpOverrides.current;
    HttpOverrides.global = null;
  });
  tearDown(() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    HttpOverrides.global = overrides;
    PathProviderPlatform.instance = old;
    await deleteTempDirWhenReleased(root);
  });
  for (final mode in ['nextgen-empty', 'nextgen-restore', 'nextgen-edited']) {
    testWidgets('$mode: real composer tap and stock submission identity', (
      t,
    ) async {
      mockChatImageRecovery();
      await t.binding.setSurfaceSize(const Size(900, 1200));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final g = _Ng(_connection);
      final ng = NgChatController(g, sessionId: 'stored')
        ..runtimeId = 'runtime';
      addTearDown(() async {
        ng.dispose();
        g.dispose();
      });
      final empty = mode.endsWith('empty'),
          restore = !empty,
          edited = mode.endsWith('edited');
      final target = PreparedImageTarget(
        _connection,
        'stored',
        PreparedImageTransport.nextgenCanonical,
      );
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j4L8AAAAASUVORK5CYII=',
      );
      final f = await t.runAsync(
        () => File('${root.path}/source.png').writeAsBytes(png),
      );
      final image = AttachmentDraft(
        id: 'image',
        cachedPath: f!.path,
        name: 'photo.png',
        byteLength: png.length,
        mediaType: 'image/png',
        kind: AttachmentDraftKind.image,
        sanitized: true,
      );
      const caption = '  My image  ';
      PreparedImageAttempt? prepared;
      if (restore) {
        prepared = await t.runAsync(() async {
          final s = PreparedImageStore.shared;
          final cap = await s.capture([image]);
          final result = await s.prepare(
            target,
            caption,
            cap,
            prompt: caption.trim(),
            wireImages: [
              {'path': '/frozen/path', 'mime': 'image/png'},
            ],
          );
          await f.delete();
          return result;
        });
      }
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
          home: NgScope(
            connManager: ConnectionManager(
              await SharedPreferences.getInstance(),
            ),
            gateway: g,
            connections: [g.connection],
            switchTo: (_) async {},
            addGateway: () async {},
            signOut: (_) async {},
            reload: () async {},
            signInAgain: () async {},
            child: Scaffold(
              body: NgChatView(
                chat: ng,
                onOpenSidebar: () {},
                onNewChat: () {},
              ),
            ),
          ),
        ),
      );
      if (empty) {
        await pumpChatUpdates(t);
        for (var i = 0; i < 30; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await t.pump();
        }
        expect(find.text('Recover image draft…'), findsNothing);
        expect(find.byType(TextField), findsWidgets);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(minutes: 1));
        return;
      }
      final field = find.byType(TextField).first;
      String text() => t.widget<TextField>(field).controller!.text;
      final calls = g.prompts;
      await widgetUntil(
        t,
        () => find.text('Recover image draft…').evaluate().isNotEmpty,
      );
      expect(text(), isEmpty);
      await t.tap(find.text('Recover image draft…'));
      await widgetUntil(
        t,
        () => find.text('Unacknowledged image drafts').evaluate().isNotEmpty,
      );
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text(caption));
      await widgetUntil(t, () => text() == caption);
      await t.pump(const Duration(milliseconds: 400));
      expect(calls, isEmpty);
      if (edited) {
        await t.enterText(field, 'Edited');
        await t.pump();
      }
      await t.tap(find.byTooltip('Send'));
      await widgetUntil(t, () => calls.isNotEmpty);
      expect(calls, hasLength(1));
      final visible = edited ? 'Edited' : 'My image';
      expect(calls.single['text'], visible);
      if (edited) {
        expect(calls.single['submission_id'], isNot(prepared!.id));
        expect(calls.single['attachments'], [
          {'path': '/new/path', 'mime': 'image/png'},
        ]);
      } else {
        expect(calls.single['submission_id'], prepared!.id);
        expect(calls.single['attachments'], [
          {'path': '/frozen/path', 'mime': 'image/png'},
        ]);
      }
      // A received frame isn't the persisted ACK. Let the real receipt
      // handler retire its journal and release the socket waiter first.
      for (var i = 0; i < 100; i++) {
        await t.pump();
        final entries = await t.runAsync(
          () => PreparedImageStore.shared.list(target),
        );
        if (entries!.every((e) => e.id != calls.single['submission_id'])) {
          break;
        }
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      expect(
        await t.runAsync(
          () async => (await PreparedImageStore.shared.list(
            target,
          )).map((e) => e.id).toList(),
        ),
        edited ? [prepared.id] : isEmpty,
      );
      await t.pumpWidget(const SizedBox());
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump(const Duration(minutes: 1));
    });
  }
}
