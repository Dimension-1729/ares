import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/l10n/l10n.dart';
import 'package:hermes_android/core/models/gateway_clarify.dart';
import 'package:hermes_android/core/services/attachment_draft_service.dart';
import 'package:hermes_android/core/services/clarify_attachment_owner.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/core/widgets/gateway_clarify_dialog.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

SavedConnection _connection({int port = 9119}) => SavedConnection(
  id: 'clarify-img-conn',
  label: 'Test Gateway',
  host: '127.0.0.1',
  port: port,
  apiKey: 'fixture-key',
  singleLogin: true,
  dashboardProxied: port == 9119,
  signInMethod: 'none',
  desktopGatewayUrl: 'http://127.0.0.1:$port',
  dashboardPortOverride: port,
);

class _FakeNextGenGateway extends NextGenGateway {
  _FakeNextGenGateway(super.connection);

  bool socketConnected = true;
  final List<({String method, Map<String, dynamic> params})> calls = [];
  Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )?
  onCall;

  @override
  void start() {}

  @override
  bool get canAttachFileNow => socketConnected;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final copy = Map<String, dynamic>.from(params);
    calls.add((method: method, params: copy));
    if (onCall != null) {
      return onCall!(method, copy);
    }
    return const {'status': 'ok'};
  }

  @override
  Future<Map<String, dynamic>> callGuarded(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
    bool Function()? maySend,
  }) {
    if (maySend != null && !maySend()) {
      return Future.error(StateError('aborted by maySend'));
    }
    return call(method, params, timeout: timeout);
  }
}

Widget _wrapNg({
  required ConnectionManager manager,
  required NextGenGateway gateway,
  required Widget child,
}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: preferredSupportedLocales(),
    theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
    builder: (_, w) => NgLocalizationScope(child: w!),
    home: NgScope(
      connManager: manager,
      gateway: gateway,
      connections: [gateway.connection],
      switchTo: (_) async {},
      addGateway: () async {},
      signOut: (_) async {},
      reload: () async {},
      signInAgain: () async {},
      child: child,
    ),
  );
}

Widget _wrapClassicDialog(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

File _writeTempPngSync(Directory dir, String name) {
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  file.writeAsBytesSync(_pngBytes, flush: true);
  return file;
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() predicate, {
  int maxTries = 60,
}) async {
  await tester.pump();
  for (var i = 0; i < maxTries && !predicate(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump();
  }
  await tester.pump();
}

Future<void> _pumpIo(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 30)),
  );
  await tester.pump();
}

GatewayServerRequest _serverClarifyRequest({
  required String id,
  required String sessionId,
  required List<Map<String, dynamic>> questions,
  required List<({String id, Map<String, dynamic> result})> responses,
}) => GatewayServerRequest.forTesting(
  id: id,
  method: 'clarify',
  params: {'request_id': id, 'session_id': sessionId, 'questions': questions},
  respond: (result) {
    responses.add((id: id, result: Map<String, dynamic>.from(result)));
    return true;
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('clarifyImageReference', () {
    test('formats Desktop contract reference with JSON-encoded path', () {
      const attachment = RemoteFileAttachment(
        name: 'shot.png',
        path: '/tmp/uploads/shot "1".png',
        refText: '@file:/tmp/uploads/shot "1".png',
        uploaded: true,
      );
      final ref = clarifyImageReference(attachment);
      expect(ref, contains('@file:/tmp/uploads/shot "1".png'));
      expect(
        ref,
        contains(r'Attached image path: "/tmp/uploads/shot \"1\".png"'),
      );
      expect(ref, contains('Use vision_analyze with image_url'));
    });

    test('throws StateError when gateway returns blank path', () {
      expect(
        () => clarifyImageReference(
          const RemoteFileAttachment(
            name: 'shot.png',
            path: '   ',
            refText: '@file:x',
            uploaded: true,
          ),
        ),
        throwsStateError,
      );
    });
  });

  group('GatewayClarifyDialog images', () {
    late Directory tempRoot;
    late Directory cacheDir;
    late AttachmentDraftService drafts;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('clarify_dialog_img_');
      cacheDir = Directory('${tempRoot.path}${Platform.pathSeparator}cache')
        ..createSync();
      drafts = AttachmentDraftService(
        cacheDirectoryProvider: () async => cacheDir,
      );
    });

    tearDown(() async {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    testWidgets(
      'ordinary choice question omits image buttons and responds unchanged',
      (tester) async {
        String? sent;
        await tester.pumpWidget(
          _wrapClassicDialog(
            GatewayClarifyDialog(
              request: GatewayClarifyRequest.fromEventData({
                'request_id': 'c-plain',
                'question': 'Which mode?',
                'choices': ['Fast', 'Thorough'],
              })!,
              onRespond: (answer) async => sent = answer,
            ),
          ),
        );

        expect(find.byKey(const Key('clarify-choose-images')), findsNothing);
        expect(find.byKey(const Key('clarify-take-photo')), findsNothing);
        await tester.tap(find.byKey(const Key('clarify-choice-1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('clarify-continue')));
        await tester.pumpAndSettle();

        expect(sent, 'Thorough');
      },
    );

    testWidgets(
      'attaches image with fake picker, uploads on Continue, and cleans clarify cache',
      (tester) async {
        final png = _writeTempPngSync(tempRoot, 'dialog-shot.png');
        final composerFile = _writeTempPngSync(
          cacheDir,
          'unrelated-composer.png',
        );
        String? sent;
        final uploads = <({String name, bool hasDataUrl})>[];

        await tester.pumpWidget(
          _wrapClassicDialog(
            GatewayClarifyDialog(
              request: GatewayClarifyRequest.fromEventData({
                'request_id': 'c-img-1',
                'question': 'Inspect the screen',
                'choices': ['Buggy', 'Looks fine'],
              })!,
              attachmentDraftService: drafts,
              imagePickerOwner: 'conn:c-img-1',
              pickImages: ({required bool camera}) async => [
                XFile(png.path, name: 'dialog-shot.png'),
              ],
              onUploadImage: ({required draft, required dataUrl}) async {
                uploads.add((
                  name: draft.name,
                  hasDataUrl: dataUrl.startsWith('data:image/'),
                ));
                return AttachmentUploadReceipt(
                  refText: clarifyImageReference(
                    RemoteFileAttachment(
                      name: draft.name,
                      path: '/srv/uploads/${draft.name}',
                      refText: '@file:/srv/uploads/${draft.name}',
                      uploaded: true,
                    ),
                  ),
                );
              },
              onRespond: (answer) async => sent = answer,
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpUntil(
          tester,
          () =>
              find
                  .byWidgetPredicate(
                    (w) => w.key.toString().contains('clarify-image-'),
                  )
                  .evaluate()
                  .isNotEmpty &&
              tester
                      .widget<TextButton>(
                        find.byKey(const Key('clarify-choose-images')),
                      )
                      .onPressed !=
                  null,
        );

        await tester.tap(find.byKey(const Key('clarify-choice-0')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('clarify-continue')));
        await _pumpUntil(tester, () => sent != null);

        expect(uploads, hasLength(1));
        expect(uploads.single.hasDataUrl, isTrue);
        expect(sent, contains('Buggy'));
        expect(sent, contains('@file:/srv/uploads/'));
        expect(sent, contains('vision_analyze'));

        // Unmount cleans clarify cache while unrelated composer cache survives.
        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpUntil(
          tester,
          () => cacheDir.listSync().whereType<File>().length == 1,
        );
        expect(composerFile.existsSync(), isTrue);
      },
    );

    testWidgets(
      'handles empty cancel, permission denied, invalid file, and concurrent picker guard',
      (tester) async {
        final gate = Completer<List<XFile>>();
        var pickCount = 0;
        final badFile = File('${tempRoot.path}/not-an-image.txt')
          ..writeAsStringSync('not a png');

        var mode = 'empty';
        await tester.pumpWidget(
          _wrapClassicDialog(
            GatewayClarifyDialog(
              request: GatewayClarifyRequest.fromEventData({
                'request_id': 'c-errors',
                'question': 'Upload screenshot',
              })!,
              attachmentDraftService: drafts,
              onUploadImage: ({required draft, required dataUrl}) async =>
                  const AttachmentUploadReceipt(refText: '@file:/unused'),
              pickImages: ({required bool camera}) async {
                pickCount++;
                switch (mode) {
                  case 'empty':
                    return const [];
                  case 'denied':
                    throw PlatformException(code: 'photo_access_denied');
                  case 'bad_file':
                    return [XFile(badFile.path, name: 'not-an-image.txt')];
                  default:
                    return gate.future;
                }
              },
              onRespond: (_) async {},
            ),
          ),
        );

        // Cancel with empty selection -> no error.
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpIo(tester);
        expect(find.byKey(const Key('clarify-error')), findsNothing);

        // Permission denied -> error shown inline, dialog stays open.
        mode = 'denied';
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpUntil(
          tester,
          () => find.byKey(const Key('clarify-error')).evaluate().isNotEmpty,
        );
        expect(find.byKey(const Key('clarify-error')), findsOneWidget);

        // Invalid/unsupported file -> AttachmentDraftException error message.
        mode = 'bad_file';
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpUntil(
          tester,
          () => find
              .textContaining('Unsupported image format')
              .evaluate()
              .isNotEmpty,
        );
        expect(find.byKey(const Key('clarify-error')), findsOneWidget);
        expect(find.textContaining('Unsupported image format'), findsOneWidget);

        // Concurrent picker guard: while pending, second tap doesn't start another pick.
        mode = 'pending';
        await tester.tap(find.byKey(const Key('clarify-take-photo')));
        await _pumpIo(tester);
        final countBeforeSecondTap = pickCount;
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await tester.pump();
        expect(pickCount, countBeforeSecondTap);

        gate.complete(const []);
        await _pumpUntil(tester, () {
          final btn = tester.widget<TextButton>(
            find.byKey(const Key('clarify-choose-images')),
          );
          return btn.onPressed != null;
        });
      },
    );

    testWidgets(
      'owner/request change clears staged clarify image, deletes only own cache, and drops late pick',
      (tester) async {
        final png = _writeTempPngSync(tempRoot, 'stale-shot.png');
        final latePng = _writeTempPngSync(tempRoot, 'late-shot.png');
        final composerFile = _writeTempPngSync(cacheDir, 'composer-owned.png');
        final latePicker = Completer<List<XFile>>();
        String? sentForNewRequest;
        var triggerLatePick = false;

        Widget buildFor(GatewayClarifyRequest req, {String? owner}) =>
            _wrapClassicDialog(
              GatewayClarifyDialog(
                request: req,
                attachmentDraftService: drafts,
                imagePickerOwner: owner,
                onUploadImage: ({required draft, required dataUrl}) async =>
                    const AttachmentUploadReceipt(
                      refText: '@file:/srv/late.png',
                    ),
                pickImages: ({required bool camera}) async {
                  if (triggerLatePick) return latePicker.future;
                  if (req.requestId == 'c-old') return [XFile(png.path)];
                  return const [];
                },
                onRespond: (answer) async => sentForNewRequest = answer,
              ),
            );

        final reqOld = GatewayClarifyRequest.fromEventData({
          'request_id': 'c-old',
          'question': 'Old question',
        })!;
        final reqNew = GatewayClarifyRequest.fromEventData({
          'request_id': 'c-new',
          'question': 'New question',
          'choices': ['Yes'],
        })!;

        await tester.pumpWidget(buildFor(reqOld, owner: 'owner-1'));
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpUntil(
          tester,
          () => cacheDir.listSync().whereType<File>().length == 2,
        );

        final filesWithDraft = cacheDir.listSync().whereType<File>().toList();
        expect(filesWithDraft.length, 2);
        final clarifyCached = filesWithDraft.firstWhere(
          (f) => f.path != composerFile.path,
        );
        expect(clarifyCached.existsSync(), isTrue);

        // Start a second picker on c-old, then switch to c-new before it resolves.
        triggerLatePick = true;
        await tester.tap(find.byKey(const Key('clarify-take-photo')));
        await _pumpIo(tester);

        // Switch to a different request/owner.
        await tester.pumpWidget(buildFor(reqNew, owner: 'owner-2'));
        await _pumpUntil(tester, () => !clarifyCached.existsSync());

        expect(clarifyCached.existsSync(), isFalse);
        expect(composerFile.existsSync(), isTrue);

        // Resolve the old request's late picker now; it must be dropped.
        latePicker.complete([XFile(latePng.path, name: 'late-shot.png')]);
        await _pumpIo(tester);

        expect(cacheDir.listSync().whereType<File>().map((f) => f.path), [
          composerFile.path,
        ]);
        expect(
          find.byWidgetPredicate(
            (w) => w.key.toString().contains('clarify-image-'),
          ),
          findsNothing,
        );

        // New question answers cleanly without old image leaking.
        await tester.tap(find.byKey(const Key('clarify-choice-0')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('clarify-continue')));
        await _pumpUntil(tester, () => sentForNewRequest != null);
        expect(sentForNewRequest, 'Yes');
      },
    );

    testWidgets(
      'request switch and manual remove evict exact 112x112 resized thumbnail key',
      (tester) async {
        final pngSwitch = _writeTempPngSync(tempRoot, 'dialog-switch-112.png');
        final pngRemove = _writeTempPngSync(tempRoot, 'dialog-remove-112.png');
        final composerFile = _writeTempPngSync(
          cacheDir,
          'composer-sentinel.png',
        );
        var pickFile = pngSwitch;

        Widget buildFor(GatewayClarifyRequest req) => _wrapClassicDialog(
          GatewayClarifyDialog(
            request: req,
            attachmentDraftService: drafts,
            imagePickerOwner: 'owner:${req.requestId}',
            onUploadImage: ({required draft, required dataUrl}) async =>
                const AttachmentUploadReceipt(refText: '@file:/srv/x.png'),
            pickImages: ({required bool camera}) async => [
              XFile(pickFile.path, name: pickFile.uri.pathSegments.last),
            ],
            onRespond: (_) async {},
          ),
        );

        final reqOld = GatewayClarifyRequest.fromEventData({
          'request_id': 'c-112-old',
          'question': 'Old 112 question',
        })!;
        final reqNew = GatewayClarifyRequest.fromEventData({
          'request_id': 'c-112-new',
          'question': 'New 112 question',
        })!;

        await tester.pumpWidget(buildFor(reqOld));
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpUntil(
          tester,
          () =>
              cacheDir.listSync().whereType<File>().length == 2 &&
              find.byType(Image).evaluate().isNotEmpty,
        );

        final switchCached = cacheDir.listSync().whereType<File>().firstWhere(
          (f) => f.path != composerFile.path,
        );
        final switchProvider = tester.widget<Image>(find.byType(Image)).image;
        expect(switchProvider, isA<ResizeImage>());
        final resizedSwitch = switchProvider as ResizeImage;
        expect(resizedSwitch.width, 112);
        expect(resizedSwitch.height, 112);

        final switchKey = await tester.runAsync(
          () => ResizeImage(
            FileImage(switchCached),
            width: 112,
            height: 112,
          ).obtainKey(ImageConfiguration.empty),
        );
        await _pumpUntil(tester, () {
          final st = PaintingBinding.instance.imageCache.statusForKey(
            switchKey!,
          );
          return st.keepAlive || st.live || st.pending;
        });

        await tester.pumpWidget(buildFor(reqNew));
        await _pumpUntil(tester, () => !switchCached.existsSync());

        final switchStatusAfter = PaintingBinding.instance.imageCache
            .statusForKey(switchKey!);
        expect(switchStatusAfter.pending, isFalse);
        expect(switchStatusAfter.live, isFalse);
        expect(switchStatusAfter.keepAlive, isFalse);
        expect(composerFile.existsSync(), isTrue);

        // Manual remove on the replacement request must evict the same 112x112 key.
        pickFile = pngRemove;
        await tester.tap(find.byKey(const Key('clarify-choose-images')));
        await _pumpUntil(
          tester,
          () =>
              cacheDir.listSync().whereType<File>().length == 2 &&
              find.byType(Image).evaluate().isNotEmpty,
        );
        final removeCached = cacheDir.listSync().whereType<File>().firstWhere(
          (f) => f.path != composerFile.path,
        );
        final removeKey = await tester.runAsync(
          () => ResizeImage(
            FileImage(removeCached),
            width: 112,
            height: 112,
          ).obtainKey(ImageConfiguration.empty),
        );
        await _pumpUntil(tester, () {
          final st = PaintingBinding.instance.imageCache.statusForKey(
            removeKey!,
          );
          return st.keepAlive || st.live || st.pending;
        });

        await tester.tap(
          find.byWidgetPredicate(
            (w) => w.key.toString().contains('clarify-remove-'),
          ),
        );
        await _pumpUntil(tester, () => !removeCached.existsSync());

        final removeStatusAfter = PaintingBinding.instance.imageCache
            .statusForKey(removeKey!);
        expect(removeStatusAfter.pending, isFalse);
        expect(removeStatusAfter.live, isFalse);
        expect(removeStatusAfter.keepAlive, isFalse);
        expect(composerFile.existsSync(), isTrue);
      },
    );
  });

  group('NextGen NgChatView clarify images', () {
    late Directory tempRoot;
    late Directory cacheDir;
    late AttachmentDraftService drafts;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('ng_clarify_img_');
      cacheDir = Directory('${tempRoot.path}${Platform.pathSeparator}cache')
        ..createSync();
      drafts = AttachmentDraftService(
        cacheDirectoryProvider: () async => cacheDir,
      );
    });

    tearDown(() async {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    testWidgets(
      'uploads via file.attach matching server contract and submits clarifyImageReference; hides controls when unsupported',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        final gateway = _FakeNextGenGateway(_connection());
        gateway.onCall = (method, params) async {
          if (method == 'file.attach') {
            return {
              'attached': true,
              'name': params['name'],
              'path': '/tmp/hermes/uploads/clarify.png',
              'ref_text': '@file:/tmp/hermes/uploads/clarify.png',
              'uploaded': true,
            };
          }
          return {'status': 'ok'};
        };
        final chat = NgChatController(gateway, attachmentService: drafts)
          ..runtimeId = 'rt-ng-1';
        final png = _writeTempPngSync(tempRoot, 'ng-shot.png');
        final responses = <({String id, Map<String, dynamic> result})>[];

        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(
              chat: chat,
              clarifyImagePicker: ({required bool camera}) async => [
                XFile(png.path, name: 'ng-shot.png'),
              ],
            ),
          ),
        );
        await tester.pump();

        // First: disconnected capability -> no image buttons shown.
        gateway.socketConnected = false;
        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-1',
            sessionId: 'rt-ng-1',
            questions: [
              {'qid': 'q1', 'question': 'What is wrong?'},
            ],
            responses: responses,
          ),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
          findsNothing,
        );
        expect(chat.canAttachToClarify(chat.request!), isFalse);

        // Capability returns on a fresh request -> buttons appear, attach + answer uploads.
        gateway.socketConnected = true;
        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-2',
            sessionId: 'rt-ng-1',
            questions: [
              {'qid': 'q1', 'question': 'Attach screenshot'},
              {
                'qid': 'q2',
                'question': 'Priority',
                'choices': ['High', 'Low'],
              },
            ],
            responses: responses,
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('ng-clarify-take-photo-0')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
        );
        await _pumpUntil(
          tester,
          () =>
              find
                  .byWidgetPredicate(
                    (w) => w.key.toString().contains('ng-clarify-image-0-'),
                  )
                  .evaluate()
                  .isNotEmpty &&
              tester
                      .widget<TextButton>(
                        find.byKey(
                          const ValueKey('ng-clarify-choose-images-0'),
                        ),
                      )
                      .onPressed !=
                  null,
        );

        // Choose Priority='High' for q2 as well.
        await tester.ensureVisible(
          find.byKey(const ValueKey('clarify-choice-1-0')),
        );
        await tester.tap(find.byKey(const ValueKey('clarify-choice-1-0')));
        await tester.pump();

        // Simulate orientation/window resize and confirm staged image survives.
        tester.view.physicalSize = const Size(1400, 900);
        await tester.pump();
        expect(
          find.byWidgetPredicate(
            (w) => w.key.toString().contains('ng-clarify-image-0-'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const ValueKey('clarify-answer')),
        );
        await tester.tap(find.byKey(const ValueKey('clarify-answer')));
        await _pumpUntil(tester, () => responses.isNotEmpty);

        final attachCall = gateway.calls.firstWhere(
          (c) => c.method == 'file.attach',
        );
        expect(attachCall.params['session_id'], 'rt-ng-1');
        expect(attachCall.params['path'], '');
        expect(
          (attachCall.params['data_url'] as String).startsWith('data:image/'),
          isTrue,
        );

        final answerResp = responses.single;
        expect(answerResp.id, 'srv-2');
        final answers = Map<String, dynamic>.from(
          answerResp.result['answers'] as Map,
        );
        expect(
          answers['q1'].toString(),
          contains('@file:/tmp/hermes/uploads/clarify.png'),
        );
        expect(
          answers['q1'].toString(),
          contains('Use vision_analyze with image_url'),
        );
        expect(answers['q2'], 'High');

        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      },
    );

    testWidgets(
      'explains instead of silently dropping staged image if capability becomes unsupported before Answer',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        final gateway = _FakeNextGenGateway(_connection());
        final chat = NgChatController(gateway, attachmentService: drafts)
          ..runtimeId = 'rt-ng-drop';
        final png = _writeTempPngSync(tempRoot, 'ng-drop.png');
        final responses = <({String id, Map<String, dynamic> result})>[];

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(
              chat: chat,
              clarifyImagePicker: ({required bool camera}) async => [
                XFile(png.path, name: 'ng-drop.png'),
              ],
            ),
          ),
        );
        await tester.pump();

        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-drop',
            sessionId: 'rt-ng-drop',
            questions: [
              {'qid': 'q1', 'question': 'Attach image'},
            ],
            responses: responses,
          ),
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
        );
        await _pumpUntil(
          tester,
          () =>
              find
                  .byWidgetPredicate(
                    (w) => w.key.toString().contains('ng-clarify-image-0-'),
                  )
                  .evaluate()
                  .isNotEmpty &&
              tester
                      .widget<TextButton>(
                        find.byKey(
                          const ValueKey('ng-clarify-choose-images-0'),
                        ),
                      )
                      .onPressed !=
                  null,
        );

        // Capability drops before user hits Answer.
        gateway.socketConnected = false;
        await tester.tap(find.byKey(const ValueKey('clarify-answer')));
        await tester.pump();

        expect(find.byKey(const ValueKey('ng-clarify-error')), findsOneWidget);
        expect(responses, isEmpty);
        expect(
          find.byWidgetPredicate(
            (w) => w.key.toString().contains('ng-clarify-image-0-'),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      },
    );

    testWidgets(
      'new clarify request deletes only old clarify cache and does not leak image to replacement question',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        final gateway = _FakeNextGenGateway(_connection());
        final chat = NgChatController(gateway, attachmentService: drafts)
          ..runtimeId = 'rt-ng-switch';
        final png = _writeTempPngSync(tempRoot, 'ng-old.png');
        final composerCached = _writeTempPngSync(
          cacheDir,
          'composer-draft.png',
        );
        final responses = <({String id, Map<String, dynamic> result})>[];

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(
              chat: chat,
              clarifyImagePicker: ({required bool camera}) async => [
                XFile(png.path, name: 'ng-old.png'),
              ],
            ),
          ),
        );
        await tester.pump();

        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-old',
            sessionId: 'rt-ng-switch',
            questions: [
              {'qid': 'q1', 'question': 'Old prompt'},
            ],
            responses: responses,
          ),
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
        );
        await _pumpUntil(
          tester,
          () =>
              cacheDir.listSync().whereType<File>().length == 2 &&
              find
                  .byWidgetPredicate(
                    (w) => w.key.toString().contains('ng-clarify-image-0-'),
                  )
                  .evaluate()
                  .isNotEmpty &&
              tester
                      .widget<TextButton>(
                        find.byKey(
                          const ValueKey('ng-clarify-choose-images-0'),
                        ),
                      )
                      .onPressed !=
                  null,
        );

        final cachedBeforeSwitch = cacheDir
            .listSync()
            .whereType<File>()
            .toList();
        expect(cachedBeforeSwitch.length, 2);
        final composerPath = composerCached.absolute.uri.toFilePath();
        final clarifyCached = cachedBeforeSwitch.firstWhere(
          (f) => f.absolute.uri.toFilePath() != composerPath,
        );

        // Gateway issues a new clarify request (different identity).
        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-new',
            sessionId: 'rt-ng-switch',
            questions: [
              {
                'qid': 'q1',
                'question': 'New prompt',
                'choices': ['Proceed'],
              },
            ],
            responses: responses,
          ),
        );
        await _pumpUntil(tester, () => !clarifyCached.existsSync());

        expect(clarifyCached.existsSync(), isFalse);
        expect(composerCached.existsSync(), isTrue);
        expect(
          find.byWidgetPredicate(
            (w) => w.key.toString().contains('ng-clarify-image-'),
          ),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('clarify-choice-0-0')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('clarify-answer')));
        await tester.pump();

        expect(gateway.calls.where((c) => c.method == 'file.attach'), isEmpty);
        final answerResp = responses.single;
        expect(answerResp.id, 'srv-new');
        expect(answerResp.result['answers'], {'q1': 'Proceed'});

        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      },
    );

    testWidgets(
      'request switch and manual remove evict exact 96x96 resized thumbnail key',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        final manager = ConnectionManager(prefs);
        final gateway = _FakeNextGenGateway(_connection());
        final chat = NgChatController(gateway, attachmentService: drafts)
          ..runtimeId = 'rt-ng-evict-96';
        final pngSwitch = _writeTempPngSync(tempRoot, 'ng-switch-96.png');
        final pngRemove = _writeTempPngSync(tempRoot, 'ng-remove-96.png');
        final composerCached = _writeTempPngSync(
          cacheDir,
          'composer-draft.png',
        );
        final responses = <({String id, Map<String, dynamic> result})>[];
        var pickFile = pngSwitch;

        await tester.pumpWidget(
          _wrapNg(
            manager: manager,
            gateway: gateway,
            child: NgChatView(
              chat: chat,
              clarifyImagePicker: ({required bool camera}) async => [
                XFile(pickFile.path, name: pickFile.uri.pathSegments.last),
              ],
            ),
          ),
        );
        await tester.pump();

        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-evict-old',
            sessionId: 'rt-ng-evict-96',
            questions: [
              {'qid': 'q1', 'question': 'Old 96 prompt'},
            ],
            responses: responses,
          ),
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
        );
        await _pumpUntil(
          tester,
          () =>
              cacheDir.listSync().whereType<File>().length == 2 &&
              find.byType(Image).evaluate().isNotEmpty,
        );

        final composerPath = composerCached.absolute.uri.toFilePath();
        final switchCached = cacheDir.listSync().whereType<File>().firstWhere(
          (f) => f.absolute.uri.toFilePath() != composerPath,
        );
        final switchProvider = tester.widget<Image>(find.byType(Image)).image;
        expect(switchProvider, isA<ResizeImage>());
        final resizedSwitch = switchProvider as ResizeImage;
        expect(resizedSwitch.width, 96);
        expect(resizedSwitch.height, 96);

        final switchKey = await tester.runAsync(
          () => ResizeImage(
            FileImage(switchCached),
            width: 96,
            height: 96,
          ).obtainKey(ImageConfiguration.empty),
        );
        await _pumpUntil(tester, () {
          final st = PaintingBinding.instance.imageCache.statusForKey(
            switchKey!,
          );
          return st.keepAlive || st.live || st.pending;
        });

        gateway.acceptServerRequest(
          _serverClarifyRequest(
            id: 'srv-evict-new',
            sessionId: 'rt-ng-evict-96',
            questions: [
              {'qid': 'q1', 'question': 'New 96 prompt'},
            ],
            responses: responses,
          ),
        );
        await _pumpUntil(tester, () => !switchCached.existsSync());

        final switchStatusAfter = PaintingBinding.instance.imageCache
            .statusForKey(switchKey!);
        expect(switchStatusAfter.pending, isFalse);
        expect(switchStatusAfter.live, isFalse);
        expect(switchStatusAfter.keepAlive, isFalse);
        expect(composerCached.existsSync(), isTrue);

        // Manual remove on replacement request must also evict the exact 96x96 key.
        pickFile = pngRemove;
        await tester.tap(
          find.byKey(const ValueKey('ng-clarify-choose-images-0')),
        );
        await _pumpUntil(
          tester,
          () =>
              cacheDir.listSync().whereType<File>().length == 2 &&
              find.byType(Image).evaluate().isNotEmpty,
        );
        final removeCached = cacheDir.listSync().whereType<File>().firstWhere(
          (f) => f.absolute.uri.toFilePath() != composerPath,
        );
        final removeKey = await tester.runAsync(
          () => ResizeImage(
            FileImage(removeCached),
            width: 96,
            height: 96,
          ).obtainKey(ImageConfiguration.empty),
        );
        await _pumpUntil(tester, () {
          final st = PaintingBinding.instance.imageCache.statusForKey(
            removeKey!,
          );
          return st.keepAlive || st.live || st.pending;
        });

        final removeButton = find.byWidgetPredicate(
          (w) => w.key.toString().contains('ng-clarify-remove-0-'),
        );
        await tester.ensureVisible(removeButton);
        await tester.pump();
        await tester.tap(removeButton);
        await _pumpUntil(tester, () => !removeCached.existsSync());

        final removeStatusAfter = PaintingBinding.instance.imageCache
            .statusForKey(removeKey!);
        expect(removeStatusAfter.pending, isFalse);
        expect(removeStatusAfter.live, isFalse);
        expect(removeStatusAfter.keepAlive, isFalse);
        expect(composerCached.existsSync(), isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        chat.dispose();
        gateway.dispose();
        await tester.pump(const Duration(seconds: 21));
      },
    );
  });
}
