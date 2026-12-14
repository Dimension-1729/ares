import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_bridge.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_models.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_annotate_script.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_controller.dart';
import 'package:hermes_android/core/agent_browser/agent_browser_platform.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/attachment_draft_service.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_l10n.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:hermes_android/nextgen/ui/agent_browser_pane.dart';

import 'support/fake_agent_browser_engine.dart';

final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  // Contract reference: hermes-agent/apps/desktop/src/lib/preview-annotate/in-page.ts
  // and hermes-agent/apps/desktop/src/lib/preview-annotate/in-page.test.ts.
  group('In-page secret redaction executed in Node', () {
    test(
      'redacts password fields, hidden inputs, secret attributes, secret textareas, OTP/card fields and flags secret regions',
      () async {
        final which = await Process.run('which', ['node']);
        if (which.exitCode != 0) {
          return;
        }

        final runner =
            '''
const factory = ${AgentBrowserAnnotateScript.source};

class FakeEl {
  constructor(tag, attrs = {}, text = '', rect = null) {
    this.nodeType = 1;
    this.tagName = tag.toUpperCase();
    this.attrs = Object.assign({}, attrs);
    this.id = attrs.id || '';
    this.type = attrs.type || '';
    this.value = attrs.value || '';
    this._text = text;
    this.children = [];
    this.parentElement = null;
    this.listeners = {};
    this.style = {
      props: {},
      setProperty(k, v) { this.props[k] = String(v); },
      getPropertyValue(k) { return this.props[k] || ''; }
    };
    this.isConnected = true;
    this._rect = rect || { left: 10, top: 10, width: 120, height: 32 };
  }
  get textContent() {
    if (this.children.length === 0) return this._text;
    return this._text + this.children.map(c => c.textContent).join('');
  }
  set textContent(v) {
    this._text = String(v);
    this.children = [];
  }
  getAttribute(k) {
    if (k === 'id' && this.id) return this.id;
    return Object.prototype.hasOwnProperty.call(this.attrs, k) ? this.attrs[k] : null;
  }
  setAttribute(k, v) {
    this.attrs[k] = String(v);
    if (k === 'id') this.id = String(v);
  }
  hasAttribute(k) {
    return Object.prototype.hasOwnProperty.call(this.attrs, k);
  }
  getAttributeNames() {
    return Object.keys(this.attrs);
  }
  appendChild(c) {
    c.parentElement = this;
    this.children.push(c);
    return c;
  }
  remove() { this.isConnected = false; }
  addEventListener(t, fn) {
    (this.listeners[t] = this.listeners[t] || []).push(fn);
  }
  removeEventListener(t, fn) {
    const arr = this.listeners[t];
    if (!arr) return;
    const idx = arr.indexOf(fn);
    if (idx !== -1) arr.splice(idx, 1);
  }
  dispatch(t, ev) {
    const arr = this.listeners[t] || [];
    for (const fn of arr.slice()) fn(ev);
  }
  attachShadow() {
    const root = new FakeEl('shadow');
    this.shadowRoot = root;
    return root;
  }
  getBoundingClientRect() {
    const r = this._rect;
    return {
      left: r.left,
      top: r.top,
      right: r.left + r.width,
      bottom: r.top + r.height,
      width: r.width,
      height: r.height,
      x: r.left,
      y: r.top
    };
  }
  cloneNode(deep) {
    const copy = new FakeEl(this.tagName, Object.assign({}, this.attrs), this._text, Object.assign({}, this._rect));
    copy.value = this.value;
    copy.type = this.type;
    copy.id = this.id;
    if (deep) {
      for (const child of this.children) {
        copy.appendChild(child.cloneNode(true));
      }
    }
    return copy;
  }
  querySelectorAll(sel) {
    const out = [];
    const walk = (node) => {
      for (const ch of node.children) {
        if (sel === '*') {
          out.push(ch);
        } else if (sel.includes('input')) {
          const t = ch.tagName.toLowerCase();
          if (t === 'input' || t === 'textarea' || t === 'select' || ch.hasAttribute('data-secret')) {
            out.push(ch);
          }
        }
        walk(ch);
      }
    };
    walk(this);
    return out;
  }
  get outerHTML() {
    const tag = this.tagName.toLowerCase();
    const attrs = Object.keys(this.attrs)
      .map(k => ' ' + k + '="' + String(this.attrs[k]) + '"')
      .join('');
    if (tag === 'input') return '<' + tag + attrs + '>';
    const inner = this._text + this.children.map(c => c.outerHTML).join('');
    return '<' + tag + attrs + '>' + inner + '</' + tag + '>';
  }
}

const root = new FakeEl('html');
const body = new FakeEl('body');
root.appendChild(body);

// Login form with password (both attr + live typed value), hidden CSRF token,
// secret data-api-key attribute, secret textarea, OTP, card number, and safe email.
const form = new FakeEl('form', { 'data-api-key': 'sk-live-1234567890' }, '', { left: 10, top: 10, width: 220, height: 140 });
const passInput = new FakeEl('input', { type: 'password', id: 'pw', value: 'hunter2' }, '', { left: 20, top: 30, width: 180, height: 28 });
passInput.value = 'typed-secret-999';
const csrfInput = new FakeEl('input', { type: 'hidden', name: 'csrf', value: 'tok_abc' }, '', { left: 0, top: 0, width: 0, height: 0 });
const emailInput = new FakeEl('input', { type: 'email', value: 'me@example.com' }, '', { left: 20, top: 68, width: 180, height: 28 });
const secretArea = new FakeEl('textarea', { name: 'id_token' }, 'BEGIN PRIVATE KEY', { left: 20, top: 100, width: 180, height: 40 });
secretArea.value = 'BEGIN PRIVATE KEY';
const otpInput = new FakeEl('input', { type: 'text', autocomplete: 'one-time-code', value: '482910' }, '', { left: 260, top: 30, width: 100, height: 28 });
const secretBadge = new FakeEl('span', { 'data-secret': 'true' }, 'top-secret-badge', { left: 260, top: 80, width: 100, height: 24 });
const safeButton = new FakeEl('button', { id: 'continue' }, 'Continue', { left: 400, top: 300, width: 120, height: 36 });

form.appendChild(passInput);
form.appendChild(csrfInput);
form.appendChild(emailInput);
form.appendChild(secretArea);
body.appendChild(form);
body.appendChild(otpInput);
body.appendChild(secretBadge);
body.appendChild(safeButton);

let hitTarget = form;
let hostEl = null;

const doc = {
  documentElement: root,
  body: body,
  scrollingElement: { scrollLeft: 0, scrollTop: 0 },
  createElement(tag) {
    const el = new FakeEl(tag);
    if (tag === 'ares-annotate') hostEl = el;
    return el;
  },
  querySelectorAll(sel) {
    if (sel === 'ares-annotate') return [];
    return root.querySelectorAll(sel);
  },
  querySelector() { return null; },
  elementFromPoint() { return hitTarget; },
  addEventListener() {},
  removeEventListener() {}
};

const win = {
  scrollX: 0,
  scrollY: 0,
  getComputedStyle() {
    return {
      display: 'block',
      visibility: 'visible',
      opacity: '1',
      getPropertyValue(k) { return k === 'color' ? 'rgb(10, 10, 10)' : ''; }
    };
  },
  addEventListener() {},
  removeEventListener() {},
  requestAnimationFrame() { return 1; },
  cancelAnimationFrame() {}
};

const api = factory(doc, win);
api.install();

function clickAt(target, x, y) {
  hitTarget = target;
  hostEl.dispatch('mousedown', { button: 0, clientX: x, clientY: y, preventDefault() {}, stopPropagation() {} });
  hostEl.dispatch('mouseup', { button: 0, clientX: x + 1, clientY: y + 1, preventDefault() {}, stopPropagation() {} });
}

function dragBox(x1, y1, x2, y2) {
  hostEl.dispatch('mousedown', { button: 0, clientX: x1, clientY: y1, preventDefault() {}, stopPropagation() {} });
  hostEl.dispatch('mouseup', { button: 0, clientX: x2, clientY: y2, preventDefault() {}, stopPropagation() {} });
}

clickAt(form, 30, 30);
clickAt(passInput, 30, 40);
clickAt(otpInput, 270, 40);
clickAt(secretBadge, 270, 88);
clickAt(safeButton, 420, 310);
// Dragged area overlapping password input (20..200, 30..58)
dragBox(15, 25, 160, 60);
// Dragged area far away from any secret input
dragBox(400, 290, 520, 350);

const events = api.drain();
api.teardown();
process.stdout.write(JSON.stringify({ events }));
''';

        final proc = await Process.run('node', ['-e', runner]);
        expect(proc.exitCode, 0, reason: 'node stderr: ${proc.stderr}');
        final out = jsonDecode(proc.stdout as String) as Map<String, dynamic>;
        final events = (out['events'] as List).cast<Map<String, dynamic>>();
        expect(events, hasLength(7));

        // 1. Form containing password + hidden CSRF + data-api-key + secret textarea + safe email
        final formEv = events[0];
        expect(formEv['type'], 'pick-element');
        expect(formEv['coversSecret'], isTrue);
        final formId = formEv['identity'] as Map<String, dynamic>;
        expect(formId['html'], isNot(contains('hunter2')));
        expect(formId['html'], isNot(contains('typed-secret-999')));
        expect(formId['html'], isNot(contains('tok_abc')));
        expect(formId['html'], isNot(contains('sk-live-1234567890')));
        expect(formId['html'], isNot(contains('BEGIN PRIVATE KEY')));
        expect(formId['text'], isNot(contains('BEGIN PRIVATE KEY')));
        expect(formId['html'], contains('[redacted]'));
        // Non-secret email input keeps its value (targeted redaction).
        expect(formId['html'], contains('me@example.com'));

        // 2. Direct password input pick
        final passEv = events[1];
        expect(passEv['coversSecret'], isTrue);
        final passId = passEv['identity'] as Map<String, dynamic>;
        expect(passId['html'], isNot(contains('hunter2')));
        expect(passId['html'], isNot(contains('typed-secret-999')));
        expect(passId['html'], contains('[redacted]'));

        // 3. OTP autocomplete input
        final otpEv = events[2];
        expect(otpEv['coversSecret'], isTrue);
        expect((otpEv['identity'] as Map)['html'], isNot(contains('482910')));

        // 4. data-secret span
        final badgeEv = events[3];
        expect(badgeEv['coversSecret'], isTrue);
        expect(
          (badgeEv['identity'] as Map)['text'],
          isNot(contains('top-secret-badge')),
        );
        expect(
          (badgeEv['identity'] as Map)['html'],
          isNot(contains('top-secret-badge')),
        );

        // 5. Safe button away from secret fields
        final safeEv = events[4];
        expect(safeEv['coversSecret'], isFalse);
        expect((safeEv['identity'] as Map)['text'], 'Continue');

        // 6. Dragged area overlapping password field -> coversSecret: true
        final secretAreaEv = events[5];
        expect(secretAreaEv['type'], 'pick-area');
        expect(secretAreaEv['coversSecret'], isTrue);

        // 7. Dragged area away from secret fields -> coversSecret: false
        final safeAreaEv = events[6];
        expect(safeAreaEv['type'], 'pick-area');
        expect(safeAreaEv['coversSecret'], isFalse);
      },
    );
  });

  group('Dart bridge & controller screenshot skipping for secret fields', () {
    late FakeAgentBrowserEngine fakeEngine;
    late AgentBrowserController controller;
    late AgentBrowserPlatform originalPlatform;

    setUp(() {
      originalPlatform = AgentBrowserPlatform.instance;
      fakeEngine = FakeAgentBrowserEngine(
        supportsRegionScreenshot: true,
        captureHandler: (_) async => _samplePng,
        jsHandler: (script) async =>
            jsonEncode(<String, Object?>{'ok': true, 'installed': true}),
      );
      AgentBrowserPlatform.instance = AgentBrowserPlatform(
        engineFactory: () => fakeEngine,
        supportedOverride: true,
        linuxOverride: false,
      );
      controller = AgentBrowserController(
        initiallyMounted: true,
        actionSettleDelay: Duration.zero,
        annotatePollInterval: Duration.zero,
        annotateCaptureSettleDelay: Duration.zero,
      );
    });

    tearDown(() {
      controller.dispose();
      AgentBrowserPlatform.instance = originalPlatform;
    });

    test(
      'skips screenshot capture when a pin covers a password field and omits image from staged prompt',
      () async {
        await controller.openUrl('https://example.com/login');
        fakeEngine.finishLoad('https://example.com/login', title: 'Login');
        await controller.startAnnotate();

        // Even if an untrusted page lies with coversSecret: false on a password
        // input, the Dart bridge detects type="password", scrubs the value, and
        // marks coversSecret: true so no screenshot is ever captured.
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-element',
                'rect': <String, Object?>{
                  'x': 20,
                  'y': 30,
                  'width': 180,
                  'height': 32,
                },
                'coversSecret': false,
                'identity': <String, Object?>{
                  'tag': 'input',
                  'selector': '#pw',
                  'text': '',
                  'html': '<input id="pw" type="password" value="hunter2">',
                  'css': <String, Object?>{'color': 'rgb(0, 0, 0)'},
                },
              },
            ],
          }),
        );

        expect(fakeEngine.capturedRects, isEmpty);
        expect(controller.annotatePins, hasLength(1));
        final pin = controller.annotatePins.single;
        expect(pin.coversSecret, isTrue);
        expect(pin.hasScreenshot, isFalse);
        expect(pin.pngBytes, isNull);
        expect(pin.screenshotStatus, AnnotateScreenshotStatus.redactedSecret);
        expect(pin.identity!.html, isNot(contains('hunter2')));
        expect(pin.identity!.html, contains('[redacted]'));

        final tmp = await Directory.systemTemp.createTemp('ares_redact_test_');
        addTearDown(() async {
          if (await tmp.exists()) await tmp.delete(recursive: true);
        });
        final service = AttachmentDraftService(
          cacheDirectoryProvider: () async => tmp,
        );

        late String stagedPrompt;
        late List<AttachmentDraft> stagedCrops;
        final result = await stageAgentBrowserAnnotations(
          pins: controller.annotatePins,
          pageUrl: controller.url,
          service: service,
          existing: const <AttachmentDraft>[],
          commit: (prompt, crops) {
            stagedPrompt = prompt;
            stagedCrops = crops;
          },
        );

        expect(result.attachedImages, 0);
        expect(stagedCrops, isEmpty);
        expect(stagedPrompt, isNot(contains('hunter2')));
        expect(stagedPrompt, isNot(contains('Image 1 marks the target')));
        expect(
          stagedPrompt,
          contains('Screenshot: omitted (region covers a sensitive field).'),
        );
      },
    );

    test(
      'scrubs unredacted secret textarea body and data-api-key attributes in Dart bridge',
      () {
        final events = AgentBrowserAnnotateBridge.parseDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-element',
                'rect': <String, Object?>{
                  'x': 1,
                  'y': 2,
                  'width': 50,
                  'height': 20,
                },
                'coversSecret': false,
                'identity': <String, Object?>{
                  'tag': 'form',
                  'selector': 'form.auth',
                  'text': '',
                  'html':
                      '<form data-api-key="sk-999"><textarea name="id_token">TOP_SECRET_PEM</textarea></form>',
                  'css': <String, Object?>{},
                },
              },
            ],
          }),
          annotateActive: true,
          currentPinCount: 0,
        );

        expect(events, hasLength(1));
        final ev = events.single as AnnotatePickElementEvent;
        expect(ev.coversSecret, isTrue);
        expect(ev.identity.html, isNot(contains('sk-999')));
        expect(ev.identity.html, isNot(contains('TOP_SECRET_PEM')));
        expect(ev.identity.html, contains('[redacted]'));
      },
    );

    testWidgets(
      'pin strip clearly states screenshot was skipped for a password pin',
      (tester) async {
        await controller.openUrl('https://example.com/login');
        fakeEngine.finishLoad('https://example.com/login', title: 'Login');
        await controller.startAnnotate();
        await controller.ingestAnnotateDrainPayload(
          jsonEncode(<String, Object?>{
            'events': <Object?>[
              <String, Object?>{
                'type': 'pick-element',
                'rect': <String, Object?>{
                  'x': 20,
                  'y': 30,
                  'width': 180,
                  'height': 32,
                },
                'coversSecret': true,
                'identity': <String, Object?>{
                  'tag': 'input',
                  'selector': '#password',
                  'text': '',
                  'html':
                      '<input id="password" type="password" value="[redacted]">',
                  'css': <String, Object?>{},
                },
              },
            ],
          }),
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nextGenTheme(Brightness.dark, NextGenLook()),
            builder: (context, inner) => NgLocalizationScope(child: inner!),
            home: Scaffold(
              body: AgentBrowserLayout(
                controller: controller,
                chat: const Center(child: Text('CHAT')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('agent-browser-pin-status-1')),
          findsOneWidget,
        );
        expect(
          find.text('Screenshot skipped (sensitive field)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
