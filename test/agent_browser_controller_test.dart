import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_controller.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_engine.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/core/services/connection_manager.dart';
import 'package:hermes_android/core/services/preview_peer.dart';
import 'package:hermes_android/core/services/ws_client.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_agent_browser_engine.dart';

class _TestGateway extends NextGenGateway {
  _TestGateway()
    : super(
        SavedConnection(
          id: 'browser-test',
          label: 'Test',
          host: 'fixture.invalid',
          port: 9119,
          apiKey: 'k',
          desktopGatewayUrl: 'http://fixture.invalid:9119',
          singleLogin: true,
          signInMethod: 'none',
        ),
      );

  @override
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 30),
  }) async => {};

  @override
  Future<WsClient> connected({
    Duration timeout = const Duration(seconds: 20),
  }) async => throw StateError('not connected');
}

void main() {
  late _TestGateway gateway;
  late NgChatController owner;
  late NgChatController other;
  late FakeAgentBrowserEngine fakeEngine;
  late List<Map<String, dynamic>> answers;
  late List<({int code, String message})> failures;
  late AgentBrowserPlatform originalPlatform;

  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({
      AgentBrowserPlatform.enabledPrefKey: true,
    });
    originalPlatform = AgentBrowserPlatform.instance;
    fakeEngine = FakeAgentBrowserEngine();
    AgentBrowserPlatform.instance = AgentBrowserPlatform(
      engineFactory: () => fakeEngine,
      supportedOverride: true,
      linuxOverride: false,
      parkedAutomotiveOverride: false,
    );
    AgentBrowserPlatform.enabledNotifier.value = true;

    gateway = _TestGateway();
    owner = NgChatController(gateway, sessionId: 'stored-own', title: 'Own')
      ..runtimeId = 'rt-own';
    owner.agentBrowser.setViewMounted(true);
    owner.agentBrowser.setAppForeground(true);

    other = NgChatController(gateway, sessionId: 'stored-other', title: 'Other')
      ..runtimeId = 'rt-other';
    other.agentBrowser.setViewMounted(true);
    other.agentBrowser.setAppForeground(true);

    answers = [];
    failures = [];
  });

  tearDown(() {
    owner.dispose();
    other.dispose();
    gateway.dispose();
    AgentBrowserPlatform.instance = originalPlatform;
    AgentBrowserPlatform.enabledNotifier.value = false;
  });

  GatewayServerRequest makeReq(
    String method,
    Map<String, dynamic> params, {
    String id = 'srq-1',
    String session = 'rt-own',
    bool replayed = false,
  }) => GatewayServerRequest.forTesting(
    id: id,
    method: method,
    params: {'session_id': session, ...params},
    replayed: replayed,
    respond: (r) {
      answers.add(Map.of(r));
      return true;
    },
    fail: (code, message) {
      failures.add((code: code, message: message));
      return true;
    },
  );

  Map<String, dynamic> valueJson(int index) =>
      jsonDecode(answers[index]['value'] as String) as Map<String, dynamic>;

  test(
    'preview.open opens Agent Browser and preview.close closes matching or empty URL',
    () async {
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.open',
          sessionId: 'rt-own',
          data: const {'url': 'example.com/docs', 'label': 'Docs'},
        ),
      );
      await settle();

      expect(owner.agentBrowser.isOpen, isTrue);
      expect(owner.agentBrowser.url, 'https://example.com/docs');
      expect(owner.agentBrowser.label, 'Docs');
      expect(fakeEngine.loadedUrls.map((u) => u.toString()), [
        'https://example.com/docs',
      ]);
      expect(other.agentBrowser.isOpen, isFalse);

      // Non-matching close URL leaves it open.
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.close',
          sessionId: 'rt-own',
          data: const {'url': 'https://other.example'},
        ),
      );
      await settle();
      expect(owner.agentBrowser.isOpen, isTrue);

      // Matching URL closes it.
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.close',
          sessionId: 'rt-own',
          data: const {'url': 'example.com/docs'},
        ),
      );
      await settle();
      expect(owner.agentBrowser.isOpen, isFalse);
    },
  );

  test(
    'URL scheme refusal blocks file:, javascript:, data:, intent: and local paths',
    () async {
      for (final bad in [
        'file:///etc/passwd',
        'javascript:alert(1)',
        'data:text/html,hi',
        'intent://foo',
        '/etc/hosts',
      ]) {
        gateway.debugEmit(
          StreamEvent(
            type: 'preview.open',
            sessionId: 'rt-own',
            data: {'url': bad},
          ),
        );
        await settle();
        expect(owner.agentBrowser.isOpen, isFalse, reason: bad);
        expect(fakeEngine.loadedUrls, isEmpty, reason: bad);
      }
    },
  );

  test(
    'read, elements (full then delta), click, type, press, scroll, nav and annotations dispatch cleanly',
    () async {
      var elementsCallCount = 0;
      fakeEngine.jsHandler = (script) async {
        if (script.contains('"read"')) {
          return jsonEncode({
            'kind': 'url',
            'url': 'https://example.com',
            'title': 'Example',
            'text': 'Welcome to Example',
            'start': 0,
            'end': 18,
            'total_chars': 18,
          });
        }
        if (script.contains('"action":"elements"')) {
          elementsCallCount++;
          if (elementsCallCount == 1) {
            return jsonEncode({
              'success': true,
              'url': 'https://example.com',
              'title': 'Example',
              'elements': [
                {'ref': 'btn-sign-in', 'role': 'button', 'label': 'Sign in'},
                {
                  'ref': 'inp-search',
                  'role': 'input:search',
                  'label': 'Search',
                },
              ],
            });
          }
          return jsonEncode({
            'success': true,
            'url': 'https://example.com',
            'title': 'Example',
            'delta': {'same': 2},
          });
        }
        if (script.contains('"action":"click"')) {
          return jsonEncode({
            'success': true,
            'acted': 'clicked button "Sign in"',
            'url': 'https://example.com',
            'title': 'Example',
          });
        }
        if (script.contains('"action":"type"')) {
          return jsonEncode({
            'success': true,
            'acted': 'typed into input "Search"',
            'url': 'https://example.com',
            'title': 'Example',
          });
        }
        if (script.contains('"action":"press"') ||
            script.contains('"action":"scroll"') ||
            script.contains('"action":"pin"') ||
            script.contains('"action":"hold"') ||
            script.contains('"action":"unpin"') ||
            script.contains('"action":"strobe"')) {
          return jsonEncode({
            'success': true,
            'acted': 'done',
            'url': 'https://example.com',
            'title': 'Example',
          });
        }
        return jsonEncode({'success': false, 'error': 'unexpected'});
      };

      await owner.agentBrowser.openUrl('https://example.com');
      fakeEngine.finishLoad('https://example.com', title: 'Example');

      // read
      gateway.debugPreviewRequest(
        makeReq('preview.read', {'start': 0, 'count': 500}, id: 'r1'),
      );
      await settle();
      expect(valueJson(0)['kind'], 'url');
      expect(valueJson(0)['text'], 'Welcome to Example');

      // elements (full)
      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'elements'}, id: 'r2'),
      );
      await settle();
      expect(valueJson(1)['elements'], hasLength(2));

      // elements (delta)
      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'elements'}, id: 'r3'),
      );
      await settle();
      expect((valueJson(2)['delta'] as Map)['same'], 2);

      // click (settles + attaches delta)
      gateway.debugPreviewRequest(
        makeReq('preview.act', {
          'action': 'click',
          'ref': 'btn-sign-in',
        }, id: 'r4'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 230));
      await settle();
      expect(valueJson(3)['success'], isTrue);
      expect(valueJson(3)['acted'], 'clicked button "Sign in"');
      expect(valueJson(3)['delta'], isNotNull);

      // type — activity log MUST NEVER store typed text
      gateway.debugPreviewRequest(
        makeReq('preview.act', {
          'action': 'type',
          'ref': 'inp-search',
          'text': 'super-sensitive-query',
          'submit': true,
        }, id: 'r5'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 230));
      await settle();
      expect(valueJson(4)['success'], isTrue);
      for (final act in owner.agentBrowser.activities) {
        expect(act.target, isNot(contains('super-sensitive-query')));
      }

      // press, scroll, back, forward, reload, pin, hold, unpin, strobe
      for (final entry in [
        ('r6', {'action': 'press', 'ref': 'inp-search', 'key': 'Enter'}),
        ('r7', {'action': 'scroll', 'to': 'bottom'}),
        ('r8', {'action': 'back'}),
        ('r9', {'action': 'forward'}),
        ('r10', {'action': 'reload'}),
        ('r11', {'action': 'pin', 'ref': 'btn-sign-in', 'text': 'Here'}),
        ('r12', {'action': 'hold'}),
        ('r13', {'action': 'unpin'}),
        ('r14', {'action': 'strobe'}),
      ]) {
        gateway.debugPreviewRequest(
          makeReq('preview.act', entry.$2, id: entry.$1),
        );
        await Future<void>.delayed(const Duration(milliseconds: 210));
        await settle();
      }
      expect(fakeEngine.goBackCalls, 1);
      expect(fakeEngine.goForwardCalls, 1);
      expect(fakeEngine.reloadCalls, 1);
      expect(answers.length, 14);
    },
  );

  test('vault operation is refused with vault_unsupported', () async {
    await owner.agentBrowser.openUrl('https://bank.example');
    gateway.debugPreviewRequest(
      makeReq('preview.act', {
        'action': 'vault',
        'vault': {'operation': 'open'},
      }, id: 'v1'),
    );
    await settle();
    expect(answers, hasLength(1));
    expect(valueJson(0)['success'], isFalse);
    expect(valueJson(0)['error'], 'vault_unsupported');
    expect(fakeEngine.executedScripts, isEmpty);
  });

  test(
    'takeover refuses state-changing actions but still allows read and elements',
    () async {
      fakeEngine.jsHandler = (script) async {
        if (script.contains('"read"')) {
          return jsonEncode({
            'kind': 'url',
            'url': 'https://example.com',
            'title': 'Example',
            'text': 'Visible text',
            'start': 0,
            'end': 12,
            'total_chars': 12,
          });
        }
        return jsonEncode({
          'success': true,
          'elements': [
            {'ref': 'btn-ok', 'role': 'button', 'label': 'OK'},
          ],
        });
      };
      await owner.agentBrowser.openUrl('https://example.com');
      owner.agentBrowser.takeOver();

      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'click', 'ref': 'btn-ok'}, id: 't1'),
      );
      await settle();
      expect(valueJson(0)['success'], isFalse);
      expect(valueJson(0)['error'], 'user_control');
      expect(fakeEngine.executedScripts, isEmpty);

      // Read & elements still work during takeover.
      gateway.debugPreviewRequest(makeReq('preview.read', {}, id: 't2'));
      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'elements'}, id: 't3'),
      );
      await settle();
      expect(valueJson(1)['text'], 'Visible text');
      expect(valueJson(2)['success'], isTrue);
    },
  );

  test(
    'backgrounded or unmounted chat refuses actions with app_backgrounded',
    () async {
      await owner.agentBrowser.openUrl('https://example.com');
      owner.agentBrowser.setAppForeground(false);

      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'click', 'ref': 'btn-ok'}, id: 'b1'),
      );
      await settle();
      expect(valueJson(0)['success'], isFalse);
      expect(valueJson(0)['error'], 'app_backgrounded');
      expect(fakeEngine.executedScripts, isEmpty);

      owner.agentBrowser.setAppForeground(true);
      owner.agentBrowser.setViewMounted(false);
      gateway.debugPreviewRequest(
        makeReq('preview.act', {
          'action': 'type',
          'ref': 'inp-a',
          'text': 'hi',
        }, id: 'b2'),
      );
      await settle();
      expect(valueJson(1)['error'], 'app_backgrounded');
    },
  );

  test(
    'replayed state-changing request is refused without executing',
    () async {
      await owner.agentBrowser.openUrl('https://example.com');
      gateway.debugPreviewRequest(
        makeReq(
          'preview.act',
          {'action': 'click', 'ref': 'btn-pay'},
          id: 'rep-1',
          replayed: true,
        ),
      );
      await settle();
      expect(valueJson(0)['success'], isFalse);
      expect(valueJson(0)['error'], 'replayed_not_executed');
      expect(fakeEngine.executedScripts, isEmpty);
    },
  );

  test('cancelled request drops in-flight work and never answers', () async {
    final hold = Completer<Object?>();
    fakeEngine.jsHandler = (_) => hold.future;
    await owner.agentBrowser.openUrl('https://example.com');

    gateway.debugPreviewRequest(
      makeReq('preview.act', {'action': 'elements'}, id: 'cancel-1'),
    );
    await settle();
    gateway.resolveRequest('cancel-1');
    hold.complete(jsonEncode({'success': true, 'elements': []}));
    await settle();

    expect(answers, isEmpty);
  });

  test(
    'held future never answers after socket drop or session replacement; navigation answers page_navigated',
    () async {
      // 1. Socket drop
      var hold = Completer<Object?>();
      fakeEngine.jsHandler = (_) => hold.future;
      await owner.agentBrowser.openUrl('https://example.com');
      gateway.debugPreviewRequest(makeReq('preview.read', {}, id: 'sock-1'));
      await settle();
      gateway.debugDropSocket();
      hold.complete(jsonEncode({'kind': 'url', 'text': 'late'}));
      await settle();
      expect(answers, isEmpty);

      // 2. Page replacement / navigation mid-flight
      hold = Completer<Object?>();
      fakeEngine.jsHandler = (_) => hold.future;
      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'elements'}, id: 'nav-1'),
      );
      await settle();
      fakeEngine.emitNav(
        const AgentBrowserNavEvent(
          kind: AgentBrowserNavEventKind.started,
          url: 'https://example.com/other',
        ),
      );
      hold.complete(jsonEncode({'success': true, 'elements': []}));
      await settle();
      // Same socket and session: answered, but never with the old page's
      // inventory, so the gateway is not left to time out.
      expect(answers, hasLength(1));
      expect(valueJson(0)['success'], isFalse);
      expect(valueJson(0)['error'], 'page_navigated');
      expect(valueJson(0).containsKey('elements'), isFalse);
      answers.clear();

      // 3. Session replacement (runtimeId changed)
      hold = Completer<Object?>();
      fakeEngine.jsHandler = (_) => hold.future;
      gateway.debugPreviewRequest(makeReq('preview.read', {}, id: 'sess-1'));
      await settle();
      owner.runtimeId = 'rt-new-session';
      hold.complete(jsonEncode({'kind': 'url', 'text': 'stale-session'}));
      await settle();
      expect(answers, isEmpty);
    },
  );

  test(
    'internal timeout answers a JSON timeout error instead of hanging',
    () async {
      final stuck = Completer<Object?>();
      final shortCtrl = AgentBrowserController(
        firstCallTimeout: const Duration(milliseconds: 80),
        subsequentCallTimeout: const Duration(milliseconds: 80),
        initiallyMounted: true,
      );
      addTearDown(shortCtrl.dispose);
      fakeEngine.jsHandler = (_) => stuck.future;
      await shortCtrl.openUrl('https://example.com');

      final res = await shortCtrl.handleAct(
        {'action': 'elements'},
        replayed: false,
        isStillValid: () => true,
      );
      expect(res, isNotNull);
      expect(res!['success'], isFalse);
      expect(res['error'], 'timeout');
    },
  );

  test(
    'setting OFF shows one-time consent card and answers agent_browser_disabled',
    () async {
      AgentBrowserPlatform.enabledNotifier.value = false;
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.open',
          sessionId: 'rt-own',
          data: const {'url': 'example.com', 'label': 'Example'},
        ),
      );
      await settle();
      expect(owner.agentBrowser.isOpen, isFalse);
      expect(owner.agentBrowserConsentPrompt?.url, 'https://example.com');

      // While OFF, preview.act / preview.read answer disabled JSON error.
      gateway.debugPreviewRequest(
        makeReq('preview.act', {'action': 'elements'}, id: 'off-1'),
      );
      await settle();
      expect(valueJson(0)['success'], isFalse);
      expect(valueJson(0)['error'], 'agent_browser_disabled');
      expect(failures, isEmpty);

      // Accepting consent enables setting and opens the pending page.
      await owner.acceptAgentBrowserConsent();
      await settle();
      expect(AgentBrowserPlatform.enabledNotifier.value, isTrue);
      expect(owner.agentBrowserConsentPrompt, isNull);
      expect(owner.agentBrowser.isOpen, isTrue);
      expect(owner.agentBrowser.url, 'https://example.com');

      // Declining once suppresses repeat consent prompts in the same chat.
      owner.agentBrowser.close();
      AgentBrowserPlatform.enabledNotifier.value = false;
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.open',
          sessionId: 'rt-own',
          data: const {'url': 'example.org'},
        ),
      );
      await settle();
      expect(owner.agentBrowserConsentPrompt, isNotNull);
      owner.declineAgentBrowserConsent();
      expect(owner.agentBrowserConsentPrompt, isNull);
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.open',
          sessionId: 'rt-own',
          data: const {'url': 'example.net'},
        ),
      );
      await settle();
      expect(owner.agentBrowserConsentPrompt, isNull);
    },
  );

  test(
    'Linux unsupported shows notice on preview.open and answers agent_browser_unsupported',
    () async {
      AgentBrowserPlatform.instance = AgentBrowserPlatform(
        supportedOverride: false,
        linuxOverride: true,
      );
      gateway.debugEmit(
        StreamEvent(
          type: 'preview.open',
          sessionId: 'rt-own',
          data: const {'url': 'example.com'},
        ),
      );
      await settle();
      expect(owner.agentBrowser.isOpen, isFalse);
      expect(owner.agentBrowserUnsupportedNotice?.url, 'https://example.com');

      gateway.debugPreviewRequest(makeReq('preview.read', {}, id: 'lin-1'));
      await settle();
      expect(valueJson(0)['success'], isFalse);
      expect(valueJson(0)['error'], 'agent_browser_unsupported');
    },
  );

  test(
    'PreviewPeers reader still answers when no Agent Browser is open; -32601 when neither is open',
    () async {
      final peers = PreviewPeers();
      final release = peers.attach(
        'rt-own',
        'default',
        (
          action, {
          required start,
          required count,
          required amount,
          required direction,
        }) => {'kind': 'url', 'text': 'from-reader'},
      );
      addTearDown(release);

      // Even if Agent Browser setting is OFF, an explicitly shared reader still answers!
      AgentBrowserPlatform.enabledNotifier.value = false;
      gateway.debugPreviewRequest(
        makeReq('preview.read', {}, id: 'rd-1'),
        readerPeers: peers,
      );
      await settle();
      expect(valueJson(0)['text'], 'from-reader');

      // When Agent Browser IS open, Agent Browser takes precedence over reader.
      AgentBrowserPlatform.enabledNotifier.value = true;
      fakeEngine.jsHandler = (_) async => jsonEncode({
        'kind': 'url',
        'url': 'https://live.example',
        'title': 'Live',
        'text': 'from-agent-browser',
        'start': 0,
        'end': 18,
        'total_chars': 18,
      });
      await owner.agentBrowser.openUrl('https://live.example');
      gateway.debugPreviewRequest(
        makeReq('preview.read', {}, id: 'rd-2'),
        readerPeers: peers,
      );
      await settle();
      expect(valueJson(1)['text'], 'from-agent-browser');

      // Neither open (setting ON) -> -32601.
      owner.agentBrowser.close();
      release();
      gateway.debugPreviewRequest(
        makeReq('preview.read', {}, id: 'rd-3'),
        readerPeers: peers,
      );
      await settle();
      expect(failures, hasLength(1));
      expect(failures.first.code, -32601);
    },
  );
}
