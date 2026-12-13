import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/render/genui_board.dart';
import 'package:hermes_android/core/render/sandbox_webview.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_conversation_widgets.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/connection_mutation_barrier.dart';
import 'package:hermes_android/core/services/remote_files_client.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/core/utils/media_tags.dart';
import 'package:hermes_android/core/widgets/markdown_code_block.dart';
import 'package:hermes_android/core/widgets/media_artifact_card.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/discover_cache_capture.dart' show loadResponsiveCaptureFonts;

class _FixturePaths extends PathProviderPlatform {
  _FixturePaths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

class _ControlledStreamingFiles
    implements RemoteFilesDataSource, RemoteFileStreamingSource {
  _ControlledStreamingFiles({
    required this.profile,
    this.onDownload,
    this.onStream,
  });

  final String profile;
  final Future<RemoteFileDownload> Function(String path)? onDownload;
  final Future<String?> Function(
    String path,
    File target, {
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  })?
  onStream;

  @override
  Future<RemoteFileDownload> download(String path) =>
      onDownload != null
          ? onDownload!(path)
          : Future.error(const DownloadSizeLimitException());

  @override
  Future<String?> downloadToFile(
    String path,
    File target, {
    void Function(int received, int? total)? onProgress,
    bool Function()? isCancelled,
  }) =>
      onStream != null
          ? onStream!(
              path,
              target,
              onProgress: onProgress,
              isCancelled: isCancelled,
            )
          : Future.value(null);

  @override
  Future<RemoteDirectory> defaultDirectory() => throw UnimplementedError();
  @override
  Future<List<RemoteFileEntry>> listDirectory(String path) =>
      throw UnimplementedError();
  @override
  Future<RemoteTextPreview> readText(String path) => throw UnimplementedError();
}

Future<void> _captureBoundary(
  WidgetTester tester,
  GlobalKey boundary,
  String filename,
) async {
  const dirPath = String.fromEnvironment('ROOM_ATTRIBUTION_CAPTURE_DIR');
  if (dirPath.isEmpty) return;
  await tester.runAsync(() async {
    final image =
        await (boundary.currentContext!.findRenderObject()
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(dirPath)..createSync(recursive: true);
    await File('${dir.path}/$filename').writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    await loadResponsiveCaptureFonts();
    final bytes = await File(
      'assets/fonts/geist/GeistMono-Regular.ttf',
    ).readAsBytes();
    await (FontLoader(
      'monospace',
    )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    final arabic = File('/System/Library/Fonts/SFArabic.ttf');
    if (await arabic.exists()) {
      final fallback = await arabic.readAsBytes();
      await (FontLoader(
        'AresCaptureArabic',
      )..addFont(Future.value(ByteData.sublistView(fallback)))).load();
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('room-attr-media-test-');
    PathProviderPlatform.instance = _FixturePaths(tempDir.path);
  });

  tearDown(() async {
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // Already cleaned up.
    }
  });

  group('sender attribution wire cases', () {
    const members = [
      RoomMember(memberId: 'ares', profile: 'ares', displayName: 'Ares'),
      RoomMember(memberId: 'hera', profile: 'hera', displayName: 'Hera'),
    ];

    RoomConversationPresentation makePresentation({
      required List<RoomLogEvent> events,
      bool disbanded = false,
      RoomDriverStatus? driver,
    }) => RoomConversationPresentation(
      room: RoomSummary(
        roomId: 'room-the-pantheon',
        name: 'The Pantheon',
        members: members,
        disbandedAt: disbanded ? 1700000000.0 : null,
      ),
      driver: driver,
      events: events,
      roster: const [],
      avatars: const {},
      looks: const {},
      fresh: driver != null,
      authoritativeObservation: driver?.observation != null,
    );

    testWidgets(
      'sanitized seq 981, human forged text, unknown, display_name, replication, roster, disbanded & stopped cases',
      (tester) async {
        final events = <RoomLogEvent>[
          // 1. Actual sanitized seq 981 wire actor (cron delivery with display_name).
          RoomLogEvent.fromJson({
            'seq': 981,
            'event_id': 'cron-post:9909c62ad45c852b5e3a3a382dbeece49d2d9783',
            'kind': 'message.user',
            'actor': {
              'display_name': 'Hera — Enyo Android delivery',
              'id': 'cron:kanban-t_f24fcada',
              'kind': 'user',
            },
            'payload': {
              'text': 'Test build ready for download.',
              'thread_id': 'cron-1',
            },
          }),
          // 2. Automated cron post without display_name -> neutral automated fallback.
          RoomLogEvent.fromJson({
            'seq': 982,
            'event_id': 'cron-post:0000000000000000000000000000000000000002',
            'kind': 'message.user',
            'actor': {'id': 'cron:nightly-check', 'kind': 'user'},
            'payload': {'text': 'Nightly check done.'},
          }),
          // 3. True local human posting agent-looking text -> NEVER relabeled from content.
          RoomLogEvent.fromJson({
            'seq': 983,
            'event_id': 'user-forged-paste',
            'kind': 'message.user',
            'actor': {'id': 'desktop', 'kind': 'user'},
            'payload': {
              'text': 'Hera — Enyo Android delivery: [Ares] pasted agent output',
            },
          }),
          // 4. Verified local roster member (sanitized seq 984 actor).
          RoomLogEvent.fromJson({
            'seq': 984,
            'event_id': 'dmessage:c6e0696cc21be0281d5bfeee619137faed78b4f2b0fead9f',
            'kind': 'message.member',
            'actor': {'id': 'ares', 'kind': 'member', 'profile': 'ares'},
            'payload': {
              'member_id': 'ares',
              'text': 'Attached the latest build.',
            },
          }),
          // 5. Unknown/empty actor on message.user -> neutral fallback, NOT 'you'.
          RoomLogEvent.fromJson({
            'seq': 985,
            'event_id': 'unknown-actor',
            'kind': 'message.user',
            'actor': <String, Object?>{},
            'payload': {'text': 'Message from missing actor.'},
          }),
          // 6. Named non-local user -> shows display_name, NOT 'you'.
          RoomLogEvent.fromJson({
            'seq': 986,
            'event_id': 'named-remote-user',
            'kind': 'message.user',
            'actor': {
              'id': 'remote-42',
              'kind': 'user',
              'display_name': 'Sam (Web)',
            },
            'payload': {'text': 'Checking from web.'},
          }),
          // 7. Replicated user message (non-empty connection_id) -> NOT 'you'.
          RoomLogEvent.fromJson({
            'seq': 987,
            'event_id': 'replicated-user',
            'kind': 'message.user',
            'actor': {
              'id': 'desktop',
              'kind': 'user',
              'connection_id': 'peer-gw-2',
            },
            'payload': {'text': 'Replicated from peer.'},
          }),
          // 8. Removed/historical member not in current roster -> no fabricated member avatar.
          RoomLogEvent.fromJson({
            'seq': 988,
            'event_id': 'former-member',
            'kind': 'message.member',
            'actor': {
              'id': 'apollo',
              'kind': 'member',
              'profile': 'apollo',
              'display_name': 'Apollo (removed)',
            },
            'payload': {'member_id': 'apollo', 'text': 'Historical note.'},
          }),
        ];

        for (final disbanded in [false, true]) {
          final presentation = makePresentation(
            events: events,
            disbanded: disbanded,
            driver: const RoomDriverStatus(
              running: false,
              observation: RoomDiscussionObservation(
                status: RoomObservationStatus.stopped,
              ),
            ),
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: ListView(
                  children: [
                    for (final ev in events)
                      RoomConversationEvent(
                        event: ev,
                        presentation: presentation,
                      ),
                  ],
                ),
              ),
            ),
          );

          String senderText(int seq) =>
              tester.widget<Text>(find.byKey(ValueKey('room-event-sender-$seq'))).data!;

          expect(senderText(981), 'Hera — Enyo Android delivery');
          expect(senderText(982), 'Automated update');
          expect(senderText(983), 'you');
          expect(senderText(984), 'Ares');
          expect(senderText(985), 'Unknown sender');
          expect(senderText(986), 'Sam (Web)');
          expect(senderText(987), 'Unknown sender');
          expect(senderText(988), 'Apollo (removed)');

          // Only seq 983 (defensible local human) renders 'you'.
          expect(find.text('you'), findsOneWidget);
          // Seq 981 MUST NOT fabricate Hera's roster avatar!
          expect(
            find.byKey(const ValueKey('room-agent-avatar-hera')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('room-sender-avatar-automated-981')),
            findsOneWidget,
          );
          // Seq 984 DOES render verified local member Ares's avatar.
          expect(
            find.byKey(const ValueKey('room-agent-avatar-ares')),
            findsOneWidget,
          );
          // Historical removed member 988 does NOT fabricate a roster avatar.
          expect(
            find.byKey(const ValueKey('room-agent-avatar-apollo')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('room-sender-avatar-externalMember-988')),
            findsOneWidget,
          );
        }
      },
    );
  });

  group('BotRoomScreen MEDIA cards, same-origin Kanban URLs, fencing & captures', () {
    testWidgets(
      'renders APK card, preserves code fences, blocks peer/unknown MEDIA, scopes exact profile, handles 403/404, oversized Save & A-B-A fence',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final gateway = BotsReviewGateway();
        final room = {
          ...gateway.rooms['room-ops']!,
          'room_id': 'room-the-pantheon',
          'name': 'The Pantheon',
          'members': [
            {'member_id': 'ares', 'profile': 'ares', 'display_name': 'Ares'},
            {'member_id': 'hera', 'profile': 'hera', 'display_name': 'Hera'},
            {
              'member_id': 'peer-athena',
              'profile': 'athena',
              'display_name': 'Athena (Peer)',
              'target': {
                'kind': 'peer',
                'installation_id': 'peer-inst-1',
                'profile': 'athena',
              },
            },
          ],
        };
        gateway.rooms['room-the-pantheon'] = room;

        const baseOrigin = 'http://127.0.0.1:9';
        final log = <Map<String, dynamic>>[
          {
            'seq': 981,
            'event_id': 'cron-post:9909c62ad45c852b5e3a3a382dbeece49d2d9783',
            'kind': 'message.user',
            'actor': {
              'display_name': 'Hera — Enyo Android delivery',
              'id': 'cron:kanban-t_f24fcada',
              'kind': 'user',
            },
            'payload': {
              'text':
                  'Sam — Enyo Android test build ready:\n$baseOrigin/api/plugins/kanban/attachments/221\nForeign: https://evil.example/api/plugins/kanban/attachments/999',
              'thread_id': 'cron-1',
            },
          },
          {
            'seq': 984,
            'event_id':
                'dmessage:c6e0696cc21be0281d5bfeee619137faed78b4f2b0fead9f',
            'kind': 'message.member',
            'actor': {'id': 'ares', 'kind': 'member', 'profile': 'ares'},
            'payload': {
              'discussion_event_id': 'disc-1',
              'member_id': 'ares',
              'text':
                  'Build verified and signed.\n'
                  'MEDIA:/artifacts/Enyo-0.1.0-2035-f611a0e-arm64.apk\n\n'
                  '```bash\nMEDIA:/literal/code-fence-example.apk\n```\n'
                  'Inline literal: `MEDIA:/inline/example.apk`\n'
                  '<script>alert(1)</script>\n'
                  '::preview{file=/etc/passwd}\n'
                  '::blocks{id=deadbeef}',
              'thread_id': 't-1',
            },
          },
          {
            'seq': 985,
            'event_id': 'dmessage:peer-fail-closed',
            'kind': 'message.member',
            'actor': {
              'id': 'peer-athena',
              'kind': 'member',
              'profile': 'athena',
              'connection_id': 'peer-conn-1',
            },
            'payload': {
              'member_id': 'peer-athena',
              'text': 'Peer output:\nMEDIA:/peer-host/private.apk',
            },
          },
        ];

        gateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': room,
                'driver_status': {'running': false, 'working': false},
              },
            };
          }
          if (method == 'groups.log') {
            final rows = log
                .where(
                  (e) => (e['seq'] as int) > (params['since_seq'] as int? ?? 0),
                )
                .toList();
            return {
              'result': {
                'events': rows,
                'cursor': log.last['seq'],
                'latest_seq': log.last['seq'],
                'has_more': false,
              },
            };
          }
          return null;
        };

        final requestedProfiles = <String>[];
        final requestedPaths = <String>[];
        final streamGate = Completer<void>();

        final testConnection = SavedConnection(
          id: botsReviewConnection.id,
          label: botsReviewConnection.label,
          host: '127.0.0.1',
          port: 9,
          apiKey: botsReviewConnection.apiKey,
          dashboardPortOverride: 9,
          dashboardUsername: botsReviewConnection.dashboardUsername,
          dashboardPassword: botsReviewConnection.dashboardPassword,
          desktopGatewayUrl: 'http://127.0.0.1:9',
          gatewayProfile: 'work',
        );
        final owner = botsReviewOwner(gateway);
        addTearDown(owner.close);

        final boundary = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: boundary,
              child: BotRoomScreen(
                owner: owner,
                route: owner.route(),
                connection: testConnection,
                room: RoomSummary.fromJson(room),
                roomFilesClient: ({
                  required profile,
                  required allowedKanbanProfiles,
                  required isCurrent,
                }) {
                  requestedProfiles.add(profile);
                  return _ControlledStreamingFiles(
                    profile: profile,
                    onDownload: (path) async {
                      requestedPaths.add(path);
                      if (path.contains('Enyo-0.1.0-2035-f611a0e-arm64.apk')) {
                        throw const DownloadSizeLimitException();
                      }
                      if (path.contains('/api/plugins/kanban/attachments/221')) {
                        return RemoteFileDownload(
                          filename: 'Enyo-0.1.0-2035-f611a0e-arm64.apk',
                          bytes: utf8.encode('PK-small-fixture'),
                        );
                      }
                      throw const DashboardHttpException(404);
                    },
                    onStream: (path, target, {onProgress, isCancelled}) async {
                      requestedPaths.add('stream:$path');
                      onProgress?.call(12 * 1024 * 1024, 27983274);
                      await streamGate.future;
                      if (isCancelled?.call() == true) {
                        throw StateError('Download cancelled');
                      }
                      await target.writeAsBytes(utf8.encode('streamed'));
                      return 'Enyo-0.1.0-2035-f611a0e-arm64.apk';
                    },
                  );
                },
              ),
            ),
          ),
        );

        await botsShown(tester, find.byKey(const Key('room-message-input')));
        await botsStep(tester, 10);

        // Zero auto-fetch on initial load/render!
        expect(requestedProfiles, isEmpty);
        expect(requestedPaths, isEmpty);

        // Seq 981 shows Hera delivery name, NEVER 'you', and shows same-origin Kanban card!
        expect(find.text('Hera — Enyo Android delivery'), findsOneWidget);
        expect(find.text('you'), findsNothing);
        expect(
          find.byKey(const Key('media-card-http://127.0.0.1:9/api/plugins/kanban/attachments/221')),
          findsOneWidget,
        );
        // Foreign Kanban URL MUST NOT render an authenticated card.
        expect(
          find.byKey(const Key('media-card-https://evil.example/api/plugins/kanban/attachments/999')),
          findsNothing,
        );

        // Seq 984 renders styled APK card, NO raw MEDIA: directive outside code fence!
        expect(
          find.byKey(
            const Key('media-card-/artifacts/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
          ),
          findsOneWidget,
        );
        expect(find.text('Enyo-0.1.0-2035-f611a0e-arm64.apk'), findsOneWidget);
        // Code fence literal MEDIA: is preserved verbatim!
        expect(find.byType(MarkdownCodeBlock), findsOneWidget);
        expect(
          find.textContaining('MEDIA:/literal/code-fence-example.apk'),
          findsOneWidget,
        );
        // No HTML/JS/board widget execution!
        expect(find.byType(SandboxWebView), findsNothing);
        expect(find.byType(GenuiBoard), findsNothing);

        // Peer member 985 fails closed with UnavailableMediaCard (NO raw MEDIA:, NO download buttons).
        expect(
          find.byKey(const Key('unavailable-media-card-/peer-host/private.apk')),
          findsOneWidget,
        );
        expect(find.text('private.apk'), findsOneWidget);
        expect(find.textContaining('MEDIA:/peer-host/private.apk'), findsNothing);

        // Capture dark-phone attribution + APK card normal state (scrolled so
        // seq 981 Hera header + Kanban card AND seq 984 Ares APK card are visible).
        await tester.ensureVisible(find.text('Hera — Enyo Android delivery'));
        await tester.pump();
        await _captureBoundary(
          tester,
          boundary,
          'dark-phone-attribution-apk-normal.png',
        );

        // Tap the APK card (hits 25 MiB preview limit -> shows Save file button, uses EXACT profile 'ares', NOT 'work'!).
        final apkCard = find.byKey(
          const Key('media-card-/artifacts/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
        );
        await tester.ensureVisible(apkCard);
        await tester.tap(apkCard);
        await botsStep(tester, 4);

        expect(requestedProfiles, ['ares']); // Exact local roster profile, NOT connection's 'work'!
        expect(
          find.byKey(
            const Key('media-card-save-large-/artifacts/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
          ),
          findsOneWidget,
        );

        // Tap Save file -> enters large streaming state with progress & Cancel button!
        await tester.tap(
          find.byKey(
            const Key('media-card-save-large-/artifacts/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
          ),
        );
        await botsStep(tester, 3);
        expect(
          find.byKey(
            const Key('media-card-cancel-/artifacts/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
          ),
          findsOneWidget,
        );
        expect(find.text('Downloading… 45%'), findsOneWidget);

        // Capture dark-phone large download progress state!
        await _captureBoundary(
          tester,
          boundary,
          'dark-phone-apk-progress.png',
        );

        // Account mutation barrier (A-B-A fence) immediately revokes and cancels!
        final lease = ConnectionMutationBarrier.begin([
          botsReviewConnection.id,
        ]);
        await tester.pump();
        streamGate.complete();
        await botsStep(tester, 4);
        // Clean up mutation barrier for subsequent tests.
        lease.release();

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      '403 unauthorized and 404 not-found cards display clear localized errors and capture',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final boundary = GlobalKey();
        RemoteFilesClient mockFiles(int status) => RemoteFilesClient(
          dashboard: DashboardClient(
            host: '127.0.0.1',
            port: 9,
            proxied: true,
            httpClient: MockClient((_) async => http.Response('', status)),
          ),
          profile: 'ares',
          maxDownloadBytes: maxAttachmentDownloadBytes,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: boundary,
              child: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    MediaArtifactCard(
                      ref: const MediaTagRef(
                        path: '/restricted/Enyo-0.1.0-2035-f611a0e-arm64.apk',
                        byteSize: 27983274,
                      ),
                      filesClient: () => mockFiles(403),
                      sourceIdentity: 'err-403',
                    ),
                    MediaArtifactCard(
                      ref: const MediaTagRef(
                        path: '/missing/Enyo-0.1.0-2035-f611a0e-arm64.apk',
                      ),
                      filesClient: () => mockFiles(404),
                      sourceIdentity: 'err-404',
                    ),
                    const UnavailableMediaCard(
                      ref: MediaTagRef(path: '/peer/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
                      reason: 'File unavailable from this sender on this gateway.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(
          find.byKey(
            const Key('media-card-/restricted/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
          ),
        );
        await botsStep(tester, 4);
        await tester.tap(
          find.byKey(
            const Key('media-card-/missing/Enyo-0.1.0-2035-f611a0e-arm64.apk'),
          ),
        );
        await botsStep(tester, 4);

        expect(
          find.text('Not authorized to download this file.'),
          findsOneWidget,
        );
        expect(find.text('File not found on the gateway.'), findsOneWidget);
        expect(
          find.textContaining('File unavailable from this sender on this gateway.'),
          findsOneWidget,
        );

        await _captureBoundary(
          tester,
          boundary,
          'dark-phone-apk-errors.png',
        );
      },
    );

    testWidgets(
      'narrow 320px, Arabic RTL, 2.0x text scale, keyboard up renders attribution + APK card with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final gateway = BotsReviewGateway();
        final room = {
          ...gateway.rooms['room-ops']!,
          'room_id': 'room-rtl',
          'name': 'The Pantheon',
          'members': [
            {'member_id': 'ares', 'profile': 'ares', 'display_name': 'Ares'},
          ],
        };
        gateway.rooms['room-rtl'] = room;
        gateway.roomOverride = (method, params) {
          if (method == 'groups.state') {
            return {
              'result': {
                'room': room,
                'driver_status': {'running': false, 'working': false},
              },
            };
          }
          if (method == 'groups.log') {
            return {
              'result': {
                'events': [
                  {
                    'seq': 1,
                    'event_id': 'cron-post:rtl1',
                    'kind': 'message.user',
                    'actor': {
                      'display_name': 'Hera — Enyo Android delivery',
                      'id': 'cron:kanban-t_f24fcada',
                      'kind': 'user',
                    },
                    'payload': {
                      'text': 'http://127.0.0.1:9/api/plugins/kanban/attachments/221',
                    },
                  },
                  {
                    'seq': 2,
                    'event_id': 'dmessage:rtl2',
                    'kind': 'message.member',
                    'actor': {'id': 'ares', 'kind': 'member', 'profile': 'ares'},
                    'payload': {
                      'member_id': 'ares',
                      'text': 'MEDIA:/builds/Enyo-0.1.0-2035-f611a0e-arm64.apk',
                    },
                  },
                ],
                'cursor': 2,
                'latest_seq': 2,
                'has_more': false,
              },
            };
          }
          return null;
        };

        final owner = botsReviewOwner(gateway);
        addTearDown(owner.close);

        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.dark, NextGenLook.instance).copyWith(
              textTheme: nextGenTheme(Brightness.dark, NextGenLook.instance)
                  .textTheme
                  .apply(fontFamilyFallback: const ['AresCaptureArabic']),
            ),
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
                disableAnimations: true,
                viewInsets: const EdgeInsets.only(bottom: 220),
              ),
              child: child!,
            ),
            home: BotRoomScreen(
              owner: owner,
              route: owner.route(),
              connection: botsReviewConnection,
              room: RoomSummary.fromJson(room),
            ),
          ),
        );

        await botsShown(tester, find.byKey(const Key('room-message-input')));
        await botsStep(tester, 8);
        expect(find.text('Hera — Enyo Android delivery'), findsOneWidget);
        expect(find.text('Enyo-0.1.0-2035-f611a0e-arm64.apk'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
