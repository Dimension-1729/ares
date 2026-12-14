import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_rules.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_script.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_url.dart';

void main() {
  group('AgentBrowserUrl', () {
    test('normalises bare domains and loopback hosts like stock Hermes', () {
      expect(AgentBrowserUrl.normalize('example.com'), 'https://example.com');
      expect(
        AgentBrowserUrl.normalize('www.example.com/path?q=1'),
        'https://www.example.com/path?q=1',
      );
      expect(
        AgentBrowserUrl.normalize('`localhost:3000/app`'),
        'http://localhost:3000/app',
      );
      expect(
        AgentBrowserUrl.normalize('127.0.0.1:8080'),
        'http://127.0.0.1:8080',
      );
      expect(AgentBrowserUrl.normalize('[::1]:5173'), 'http://[::1]:5173');
    });

    test('accepts http and https URLs only', () {
      expect(AgentBrowserUrl.validate('example.com').uri?.scheme, 'https');
      expect(AgentBrowserUrl.validate('localhost:3000').uri?.scheme, 'http');
      expect(
        AgentBrowserUrl.isAllowedNavigationUrl('https://example.com/login'),
        isTrue,
      );
      expect(
        AgentBrowserUrl.isAllowedNavigationUrl('http://localhost:8000'),
        isTrue,
      );
    });

    test('refuses non-http(s) schemes and local file paths', () {
      const blocked = [
        '',
        '   ',
        'file:///etc/passwd',
        'javascript:alert(1)',
        'data:text/html,<h1>hi</h1>',
        'intent://scan/#Intent;end',
        'mailto:user@example.com',
        'tel:+61400000000',
        'about:blank',
        'blob:https://example.com/123',
        'hermes://open/chat',
        '/Users/me/index.html',
        './index.html',
        '../secret.txt',
        '~/notes.md',
        r'C:\Users\me\page.html',
      ];
      for (final raw in blocked) {
        final res = AgentBrowserUrl.validate(raw);
        expect(res.uri, isNull, reason: 'should refuse $raw');
        expect(
          res.error,
          contains('Ares can only open web pages'),
          reason: raw,
        );
        expect(
          AgentBrowserUrl.isAllowedNavigationUrl(raw),
          isFalse,
          reason: 'delegate should block $raw',
        );
      }
    });

    test('matchesCloseTarget handles empty and equivalent URLs', () {
      expect(
        AgentBrowserUrl.matchesCloseTarget('', 'https://example.com/a'),
        isTrue,
      );
      expect(
        AgentBrowserUrl.matchesCloseTarget(
          'example.com/a/',
          'https://example.com/a',
        ),
        isTrue,
      );
      expect(
        AgentBrowserUrl.matchesCloseTarget(
          'https://other.example',
          'https://example.com/a',
        ),
        isFalse,
      );
    });
  });

  group('AgentBrowserRules', () {
    test('classifies password, OTP and payment card fields as secret', () {
      expect(AgentBrowserRules.isSecretField(type: 'password'), isTrue);
      expect(AgentBrowserRules.isSecretField(type: 'PASSWORD'), isTrue);
      for (final ac in [
        'current-password',
        'new-password',
        'one-time-code',
        'cc-number',
        'cc-csc',
        'cc-exp',
        'cc-exp-month',
        'cc-exp-year',
        'section-billing cc-number',
      ]) {
        expect(
          AgentBrowserRules.isSecretField(type: 'text', autocomplete: ac),
          isTrue,
          reason: ac,
        );
      }
      expect(
        AgentBrowserRules.isSecretField(type: 'text', autocomplete: 'email'),
        isFalse,
      );
      expect(
        AgentBrowserRules.isSecretField(type: 'search', autocomplete: 'off'),
        isFalse,
      );
    });

    test('coins legible deduplicated refs without rewinding suffixes', () {
      final coined = <String, int>{};
      expect(
        AgentBrowserRules.coinRef(coined, 'button', 'Sign in'),
        'btn-sign-in',
      );
      expect(
        AgentBrowserRules.coinRef(coined, 'button', 'Sign in'),
        'btn-sign-in-1',
      );
      expect(
        AgentBrowserRules.coinRef(coined, 'input:search', 'Search docs'),
        'srch-search-docs',
      );
      expect(
        AgentBrowserRules.coinRef(coined, 'a', 'Learn more'),
        'lnk-learn-more',
      );
      expect(
        AgentBrowserRules.coinRef(coined, 'textarea', 'Notes'),
        'txt-notes',
      );
    });

    test(
      'computes full then delta inventory with added, changed, removed and rebound',
      () {
        final coined = <String, int>{};
        final n1 = Object();
        final n1b = Object();
        final n2 = Object();
        final n3 = Object();
        final n4 = Object();
        final first = AgentBrowserRules.computeInventoryDelta(
          previous: const [],
          current: [
            AgentBrowserElementRecord(
              nodeKey: n1,
              role: 'button',
              label: 'Sign in',
              stable: 'signin',
            ),
            AgentBrowserElementRecord(
              nodeKey: n1b,
              role: 'button',
              label: 'About',
              stable: 'about',
            ),
            AgentBrowserElementRecord(
              nodeKey: n2,
              role: 'button',
              label: 'Help',
              stable: 'help',
            ),
            AgentBrowserElementRecord(
              nodeKey: n3,
              role: 'input:text',
              label: 'Email',
              value: 'a@b.com',
              stable: 'email',
            ),
            AgentBrowserElementRecord(
              nodeKey: n4,
              role: 'button',
              label: 'Remove me',
            ),
          ],
          coined: coined,
          fresh: true,
        );
        expect(first.payload['elements'], isA<List<dynamic>>());
        expect(first.payload['delta'], isNull);

        // Re-render: n1 & n1b untouched, n2 rebuilt with same stable id
        // (rebound), n3 value changed, n4 removed, n5 added (churn=2, 4 < 5).
        final n2Rebuilt = Object();
        final n5 = Object();
        final second = AgentBrowserRules.computeInventoryDelta(
          previous: first.book,
          current: [
            AgentBrowserElementRecord(
              nodeKey: n1,
              role: 'button',
              label: 'Sign in',
              stable: 'signin',
            ),
            AgentBrowserElementRecord(
              nodeKey: n1b,
              role: 'button',
              label: 'About',
              stable: 'about',
            ),
            AgentBrowserElementRecord(
              nodeKey: n2Rebuilt,
              role: 'button',
              label: 'Help',
              stable: 'help',
            ),
            AgentBrowserElementRecord(
              nodeKey: n3,
              role: 'input:text',
              label: 'Email',
              value: 'c@d.com',
              stable: 'email',
            ),
            AgentBrowserElementRecord(nodeKey: n5, role: 'a', label: 'Docs'),
          ],
          coined: coined,
          fresh: false,
        );
        final delta = second.payload['delta'] as Map<String, Object?>?;
        expect(delta, isNotNull);
        expect(delta!['same'], 2);
        expect(delta['rebound'], ['btn-help']);
        expect(delta['removed'], ['btn-remove-me']);
        expect(delta['changed'], [
          {'ref': 'inp-email', 'value': 'c@d.com'},
        ]);
        expect((delta['added'] as List).length, 1);
        expect((delta['added'] as List).first['ref'], 'lnk-docs');
      },
    );

    test('decodes platform JS return quoting styles', () {
      // iOS / macOS raw JSON string
      expect(
        AgentBrowserRules.decodeJsJsonResult(
          '{"success":true,"url":"https://a.test"}',
        ),
        {'success': true, 'url': 'https://a.test'},
      );
      // Android double-encoded JSON string
      final doubleQuoted = jsonEncode(jsonEncode({'success': true, 'n': 2}));
      expect(AgentBrowserRules.decodeJsJsonResult(doubleQuoted), {
        'success': true,
        'n': 2,
      });
      // Windows already-decoded Map
      expect(
        AgentBrowserRules.decodeJsJsonResult({'success': false, 'error': 'x'}),
        {'success': false, 'error': 'x'},
      );
      expect(AgentBrowserRules.decodeJsJsonResult('null'), isNull);
    });

    test('caps paged text at 24,000 characters', () {
      final huge = 'a' * 30000;
      final res = AgentBrowserRules.windowPageText(
        url: 'https://example.com',
        title: 'Big',
        text: huge,
        start: 100,
        count: 50000,
      );
      expect(res['start'], 100);
      expect(res['end'], 24100);
      expect(res['total_chars'], 30000);
      expect((res['text'] as String).length, 24000);
    });
  });

  group('AgentBrowserScript executed in Node', () {
    test(
      'runs real ES5 engine for read, elements/delta, secret redaction, actions, stale refs and annotations',
      () async {
        final which = await Process.run('which', ['node']);
        if (which.exitCode != 0) {
          return;
        }

        // Pure JS DOM stub running the exact AgentBrowserScript.engineSource.
        final runner =
            '''
const engine = ${AgentBrowserScript.engineSource};

class FakeEvent {
  constructor(type, init) { this.type = type; Object.assign(this, init || {}); }
}
class FakeEl {
  constructor(tag, attrs = {}, text = '') {
    this.tagName = tag.toUpperCase();
    this.attrs = Object.assign({}, attrs);
    this.id = attrs.id || '';
    this.type = attrs.type || '';
    this.value = attrs.value || '';
    this.textContent = text;
    this.disabled = !!attrs.disabled;
    this.checked = !!attrs.checked;
    this.events = [];
    this.children = [];
    this.style = { props: {}, setProperty(k, v) { this.props[k] = v; } };
    this.connected = true;
    this.clicked = 0;
    this.focused = 0;
    this.form = null;
  }
  getAttribute(k) { return Object.prototype.hasOwnProperty.call(this.attrs, k) ? this.attrs[k] : null; }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  getBoundingClientRect() { return { left: 10, top: 20, right: 110, bottom: 50, width: 100, height: 30 }; }
  closest() { return null; }
  contains(other) { return other === this; }
  scrollIntoView() {}
  focus() { this.focused++; }
  click() { this.clicked++; }
  dispatchEvent(ev) { this.events.push(ev.type + (ev.key ? ':' + ev.key : '')); }
  appendChild(c) { this.children.push(c); return c; }
  remove() { this.connected = false; }
  attachShadow() { return { children: [], appendChild(c) { this.children.push(c); return c; } }; }
}

const form = { submitted: 0, requestSubmit() { this.submitted++; } };
const btnSignIn = new FakeEl('button', { id: 'go' }, 'Sign in');
const inpEmail = new FakeEl('input', { type: 'email', placeholder: 'Email', id: 'em' });
inpEmail.form = form;
const inpPass = new FakeEl('input', { type: 'password', placeholder: 'Password', value: 'hunter2', id: 'pw' });
const inpOtp = new FakeEl('input', { type: 'text', autocomplete: 'one-time-code', placeholder: 'Code', value: '123456' });
const inpCard = new FakeEl('input', { type: 'text', autocomplete: 'cc-number', placeholder: 'Card', value: '4111' });
const btnHelp1 = new FakeEl('button', {}, 'Help');
const btnHelp2 = new FakeEl('button', {}, 'Help');
const bodyEl = new FakeEl('body', {}, 'Hello world from Ares');
bodyEl.innerText = 'Hello world from Ares';

let liveList = [btnSignIn, inpEmail, inpPass, inpOtp, inpCard, btnHelp1, btnHelp2];
const doc = {
  title: 'Login Page',
  location: { href: 'https://example.com/login' },
  body: bodyEl,
  documentElement: new FakeEl('html'),
  contains(el) { return el === bodyEl || el === this.documentElement || liveList.indexOf(el) !== -1; },
  createElement(t) { return new FakeEl(t); },
  querySelectorAll() { return liveList; },
  querySelector(sel) {
    if (sel === 'body') return bodyEl;
    if (sel === '#go') return btnSignIn;
    return null;
  }
};
const win = {
  innerWidth: 1024,
  innerHeight: 768,
  scrolledBy: 0,
  scrollBy(opts) { this.scrolledBy += opts.top || 0; },
  getComputedStyle() { return { display: 'block', visibility: 'visible', opacity: '1', clip: 'auto', clipPath: 'none' }; },
  Event: FakeEvent,
  InputEvent: FakeEvent,
  MouseEvent: FakeEvent,
  PointerEvent: FakeEvent,
  KeyboardEvent: FakeEvent,
  setTimeout(fn) { return 1; },
  requestAnimationFrame() { return 1; }
};

function call(op, payload) {
  return JSON.parse(engine(doc, win, op, payload));
}

const out = {};
out.read = call('read', { start: 0, count: 11 });
out.elements1 = call('act', { action: 'elements' });
out.elements2 = call('act', { action: 'elements' });
out.click = call('act', { action: 'click', ref: 'btn-sign-in' });
out.clickCount = btnSignIn.clicked;
out.typeEmail = call('act', { action: 'type', ref: 'inp-email', text: 'sam@example.com', submit: true });
out.emailValue = inpEmail.value;
out.formSubmitted = form.submitted;
out.typePass = call('act', { action: 'type', ref: 'inp-password', text: 'secret' });
out.passValueAfter = inpPass.value;
out.typeOtp = call('act', { action: 'type', ref: 'inp-code', text: '999999' });
out.pressBodyRefused = call('act', { action: 'press', selector: 'body', key: 'j' });
out.pressBodyAllowed = call('act', { action: 'press', selector: 'body', key: 'j', allow_shortcut: true });
out.scroll = call('act', { action: 'scroll', amount: 300 });
out.scrolledBy = win.scrolledBy;
out.pin = call('act', { action: 'pin', ref: 'btn-sign-in', text: 'Primary' });
out.unpin = call('act', { action: 'unpin' });
out.hold = call('act', { action: 'hold' });
out.strobe = call('act', { action: 'strobe' });

// Navigate: old ref must now be reported stale!
doc.location.href = 'https://example.com/dashboard';
out.staleAfterNav = call('act', { action: 'click', ref: 'btn-sign-in' });

process.stdout.write(JSON.stringify(out));
''';

        final proc = await Process.run('node', ['-e', runner]);
        expect(proc.exitCode, 0, reason: 'node stderr: ${proc.stderr}');
        final out = jsonDecode(proc.stdout as String) as Map<String, dynamic>;

        // Read result shape & paging
        final read = out['read'] as Map<String, dynamic>;
        expect(read['kind'], 'url');
        expect(read['url'], 'https://example.com/login');
        expect(read['title'], 'Login Page');
        expect(read['text'], 'Hello world');
        expect(read['start'], 0);
        expect(read['end'], 11);
        expect(read['total_chars'], 21);

        // First elements call -> full inventory with deduplicated refs + redacted secrets
        final el1 = out['elements1'] as Map<String, dynamic>;
        expect(el1['success'], isTrue);
        final list = (el1['elements'] as List).cast<Map<String, dynamic>>();
        final byRef = {for (final e in list) e['ref']: e};
        expect(
          byRef.keys,
          containsAll([
            'btn-sign-in',
            'inp-email',
            'inp-password',
            'inp-code',
            'inp-card',
            'btn-help',
            'btn-help-1',
          ]),
        );
        for (final secretRef in ['inp-password', 'inp-code', 'inp-card']) {
          expect(byRef[secretRef]!['secret'], isTrue, reason: secretRef);
          expect(byRef[secretRef]!['value'], isNull, reason: secretRef);
        }

        // Second elements call -> delta with same == 7
        final el2 = out['elements2'] as Map<String, dynamic>;
        expect(el2['elements'], isNull);
        expect((el2['delta'] as Map)['same'], 7);

        // Click & type + submit
        expect((out['click'] as Map)['success'], isTrue);
        expect(out['clickCount'], 1);
        expect((out['typeEmail'] as Map)['success'], isTrue);
        expect(out['emailValue'], 'sam@example.com');
        expect(out['formSubmitted'], 1);

        // Secret field type refusal
        expect((out['typePass'] as Map)['success'], isFalse);
        expect((out['typePass'] as Map)['error'], 'secret_field');
        expect(out['passValueAfter'], 'hunter2');
        expect((out['typeOtp'] as Map)['success'], isFalse);
        expect((out['typeOtp'] as Map)['error'], 'secret_field');

        // Printable key on body refused unless allow_shortcut
        expect((out['pressBodyRefused'] as Map)['success'], isFalse);
        expect((out['pressBodyRefused'] as Map)['error'], 'shortcut_refused');
        expect((out['pressBodyAllowed'] as Map)['success'], isTrue);

        // Scroll, annotations, strobe
        expect((out['scroll'] as Map)['success'], isTrue);
        expect(out['scrolledBy'], 300);
        expect((out['pin'] as Map)['success'], isTrue);
        expect((out['unpin'] as Map)['success'], isTrue);
        expect((out['hold'] as Map)['success'], isTrue);
        expect((out['strobe'] as Map)['success'], isTrue);

        // Stale ref after navigation
        expect((out['staleAfterNav'] as Map)['success'], isFalse);
        expect(
          (out['staleAfterNav'] as Map)['error'].toString(),
          contains('stale'),
        );
      },
    );
  });
}
