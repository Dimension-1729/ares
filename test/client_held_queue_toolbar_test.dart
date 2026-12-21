import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/services/client_held_queue.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/chat_view.dart';
import 'package:hermes_android/nextgen/ui/nextgen_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/image_picker'),
          (_) async => null,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/image_picker'),
          null,
        );
  });

  test('client-held park matches the Desktop drain gate', () {
    final queue = ClientHeldQueue();
    expect(queue.park(), isFalse);
    queue.enqueue('one');
    queue.enqueue('two');
    expect(queue.park(), isTrue);
    expect(queue.takeHead(manual: false), isNull);
    expect(clientHeldQueueLabel(count: 2, parked: true), '2 queued — paused');
    queue.enqueue('three');
    expect(queue.parked, isFalse);
    expect(queue.promote(queue.entries.last.id), isTrue);
    expect(queue.entries.first.text, 'three');
    expect(queue.takeHead(manual: true)?.text, 'three');
    expect(queue.parked, isFalse);
    queue.park();
    queue.remove(queue.entries.first.id);
    queue.remove(queue.entries.single.id);
    expect(queue.parked, isFalse);
    expect(queue.entries, isEmpty);
    queue.restoreParked(['kept', '  ', 'later']);
    expect(queue.parked, isTrue);
    expect(queue.peekAuto()?.text, isNull);
    expect(queue.entries.map((entry) => entry.text), ['kept', 'later']);
    queue.unpark();
    expect(queue.peekAuto(skipId: queue.entries.first.id)?.text, 'later');
  });

  testWidgets('NextGen Stop shows N queued — paused and Resume admits once', (
    tester,
  ) async {
    final calls = <Map<String, dynamic>>[];
    final gateway = _Gateway((method, params) async {
      calls.add({'method': method, ...params});
      return {'status': 'queued'};
    });
    final chat = NgChatController(gateway, sessionId: 'stored')
      ..runtimeId = 'rt';
    addTearDown(() {
      chat.dispose();
      gateway.dispose();
    });
    await _pumpNextGen(tester, chat, gateway);
    gateway.debugEmit(
      StreamEvent(type: 'message.start', data: const {}, sessionId: 'rt'),
    );
    await tester.pump();
    chat.enqueue('later');
    await tester.pump();
    expect(find.text('1 queued'), findsOneWidget);
    expect(find.text('Resume'), findsNothing);
    expect(find.text('Pause device queue'), findsNothing);

    await tester.tap(find.byTooltip('Stop'));
    await tester.pump();
    expect(find.text('1 queued — paused'), findsOneWidget);
    expect(calls.where((call) => call['method'] == 'prompt.submit'), isEmpty);

    gateway.debugEmit(
      StreamEvent(type: 'message.complete', data: const {}, sessionId: 'rt'),
    );
    await tester.pump();
    expect(find.text('1 queued — paused'), findsOneWidget);
    expect(calls.where((call) => call['method'] == 'prompt.submit'), isEmpty);

    await tester.tap(find.text('Resume'));
    await tester.pump();
    await tester.pump();
    expect(
      calls.where((call) => call['method'] == 'prompt.submit').single['text'],
      'later',
    );
    expect(find.text('1 queued — paused'), findsNothing);
  });

  testWidgets(
    'NextGen empty Enter and row send lift a park once',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      final gateway = _Gateway((method, params) async {
        calls.add({'method': method, ...params});
        return {'status': 'queued'};
      });
      final chat = NgChatController(gateway, sessionId: 'stored')
        ..runtimeId = 'rt';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await _pumpNextGen(tester, chat, gateway);
      gateway.debugEmit(
        StreamEvent(type: 'message.start', data: const {}, sessionId: 'rt'),
      );
      await tester.pump();
      chat.enqueue('first');
      chat.enqueue('send me');
      chat.setLocalQueuePaused(true);
      await tester.pump();
      expect(find.text('2 queued — paused'), findsOneWidget);

      await tester.tap(find.byTooltip('Send queued prompt').last);
      await tester.pump();
      gateway.debugEmit(
        StreamEvent(type: 'message.complete', data: const {}, sessionId: 'rt'),
      );
      await tester.pump();
      await tester.pump();
      expect(
        calls.where((call) => call['method'] == 'prompt.submit').single['text'],
        'send me',
      );
      expect(find.text('1 queued — paused'), findsNothing);
      expect(find.text('first'), findsWidgets);

      calls.clear();
      chat.setLocalQueuePaused(true);
      await tester.pump();
      expect(find.text('1 queued — paused'), findsOneWidget);
      gateway.debugEmit(
        StreamEvent(type: 'message.complete', data: const {}, sessionId: 'rt'),
      );
      await tester.pump();
      await tester.pump();
      expect(calls.where((call) => call['method'] == 'prompt.submit'), isEmpty);
      await tester.tap(find.byKey(const ValueKey('ng-composer-field')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(
        calls.where((call) => call['method'] == 'prompt.submit').single['text'],
        'first',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'NextGen empty Enter while busy admits the head once',
    (tester) async {
      final calls = <Map<String, dynamic>>[];
      final gateway = _Gateway((method, params) async {
        calls.add({'method': method, ...params});
        return {'status': 'queued'};
      });
      final chat = NgChatController(gateway, sessionId: 'stored')
        ..runtimeId = 'rt';
      addTearDown(() {
        chat.dispose();
        gateway.dispose();
      });
      await _pumpNextGen(tester, chat, gateway);
      gateway.debugEmit(
        StreamEvent(type: 'message.start', data: const {}, sessionId: 'rt'),
      );
      await tester.pump();
      chat.enqueue('head');
      chat.enqueue('tail');
      chat.setLocalQueuePaused(true);
      await tester.pump();
      expect(find.text('2 queued — paused'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ng-composer-field')));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(calls.where((call) => call['method'] == 'prompt.submit'), isEmpty);
      expect(chat.localQueuePaused, isFalse);
      expect(chat.queued.first.text, 'head');

      gateway.debugEmit(
        StreamEvent(type: 'message.complete', data: const {}, sessionId: 'rt'),
      );
      await tester.pump();
      await tester.pump();
      expect(
        calls.where((call) => call['method'] == 'prompt.submit').single['text'],
        'head',
      );
      expect(chat.queued.single.text, 'tail');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}

class _Gateway extends NextGenGateway {
  _Gateway(this.onCall) : super(_nextGenConnection);

  final Future<Map<String, dynamic>> Function(
    String method,
    Map<String, dynamic> params,
  )
  onCall;

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) => onCall(method, params);
}

final _nextGenConnection = SavedConnection(
  id: 'c1',
  label: 'Home',
  host: '198.51.100.5',
  port: 9119,
  apiKey: '',
  desktopGatewayUrl: 'http://198.51.100.5:9119',
  singleLogin: true,
  signInMethod: 'none',
);

Future<void> _pumpNextGen(
  WidgetTester tester,
  NgChatController chat,
  NextGenGateway gateway,
) async {
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: nextGenTheme(Brightness.light, NextGenLook.instance),
      home: NgScope(
        connManager: ConnectionManager(prefs),
        gateway: gateway,
        connections: [_nextGenConnection],
        switchTo: (_) async {},
        addGateway: () async {},
        signOut: (_) async {},
        reload: () async {},
        signInAgain: () async {},
        child: Scaffold(
          body: NgChatView(chat: chat, onOpenSidebar: () {}, onNewChat: () {}),
        ),
      ),
    ),
  );
  await tester.pump();
}
