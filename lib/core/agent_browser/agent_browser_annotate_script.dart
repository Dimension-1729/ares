import 'dart:convert';

import 'agent_browser_annotate_models.dart';

/// Self-contained, ES5-compatible injected overlay script for Agent Browser
/// Annotate mode.
///
/// Mirrors Hermes Desktop's guest overlay
/// (`hermes-agent/apps/desktop/src/lib/preview-annotate/in-page.ts`, MIT
/// licence; see `NOTICE.md`), adapted for Ares's pull-only WebView boundary:
/// - No JavaScript channels, no Ares bridge object, no app credentials.
/// - Closed Shadow DOM overlay (`ares-annotate`) with CSP-safe `setProperty`
///   styles so page scripts cannot tamper with pin markers.
/// - Supports mouse click/drag, touch tap/drag, wheel scrolling, and Escape to
///   exit Annotate mode.
/// - Queues bounded pick events internally; Ares pulls them via `drain()` only
///   while Annotate mode is active.
abstract final class AgentBrowserAnnotateScript {
  /// Builds the install expression stamped with a Dart-owned [sessionId].
  ///
  /// Never skips installation based on a mutable page global such as
  /// `window.__aresAnnotateSession`; Dart owns session fencing and teardown.
  static String buildInstallCall(int sessionId) {
    return '(function(){try{'
        'if(window.__aresAnnotate&&window.__aresAnnotate.teardown){window.__aresAnnotate.teardown();}'
        'window.__aresAnnotate=null;'
        'var factory=$source;'
        'var api=factory(document,window);'
        'window.__aresAnnotate=api;'
        'api.install();'
        'var ok=!!api.isInstalled();'
        'return JSON.stringify({ok:ok,installed:ok,session:$sessionId});'
        '}catch(e){return JSON.stringify({ok:false,installed:false,session:$sessionId,error:String(e)});}})()';
  }

  /// Unconditionally tears down the overlay and removes any `<ares-annotate>`
  /// host nodes left in the document.
  static String buildTeardownCall(int sessionId) {
    return '(function(){try{'
        'if(window.__aresAnnotate&&window.__aresAnnotate.teardown){window.__aresAnnotate.teardown();}'
        'window.__aresAnnotate=null;'
        'if(document&&document.querySelectorAll){'
        'var hosts=document.querySelectorAll("ares-annotate");'
        'for(var i=0;i<hosts.length;i++){if(hosts[i]&&hosts[i].remove)hosts[i].remove();}'
        '}'
        'return JSON.stringify({ok:true,session:$sessionId});'
        '}catch(e){return JSON.stringify({ok:false,session:$sessionId,error:String(e)});}})()';
  }

  /// Syncs the numbered blue pin markers rendered on the guest page.
  static String buildSyncPinsCall(List<AnnotatePin> pins) {
    final encoded = jsonEncode(
      pins.map((p) => p.toOverlayChromeJson()).toList(growable: false),
    );
    return '(function(){try{'
        'if(!window.__aresAnnotate)return JSON.stringify({ok:false});'
        'window.__aresAnnotate.showPins($encoded);'
        'return JSON.stringify({ok:true,markers:window.__aresAnnotate.getMarkerNumbers()});'
        '}catch(e){return JSON.stringify({ok:false,error:String(e)});}})()';
  }

  /// Drains queued pick/end events from the overlay as a JSON string.
  static String buildDrainCall() {
    return '(function(){try{'
        'if(!window.__aresAnnotate)return JSON.stringify({events:[]});'
        'return JSON.stringify({events:window.__aresAnnotate.drain()});'
        '}catch(e){return JSON.stringify({events:[],error:String(e)});}})()';
  }

  /// Dresses the overlay for one region capture: validates the capture rect,
  /// re-checks sensitive/opaque overlap on the padded capture rectangle, reads
  /// live CSS/visual viewport metrics, shows only the target marker, and arms a
  /// double-`requestAnimationFrame` paint-ready handshake for [captureId].
  static String buildBeginCaptureCall(
    AnnotateRect rect,
    int number, {
    int captureId = 1,
  }) {
    final rectJson = jsonEncode(rect.toJson());
    return '(function(){try{'
        'if(!window.__aresAnnotate)return JSON.stringify({ok:false});'
        'var res=window.__aresAnnotate.beginCapture($rectJson,$number,$captureId);'
        'return JSON.stringify(res||{ok:false});'
        '}catch(e){return JSON.stringify({ok:false,error:String(e)});}})()';
  }

  /// Polls whether the double-`requestAnimationFrame` paint handshake for
  /// [captureId] has completed, re-checking viewport geometry and sensitive or
  /// opaque overlap on [rect] at the moment of readiness.
  static String buildCheckCaptureReadyCall(int captureId, AnnotateRect rect) {
    final rectJson = jsonEncode(rect.toJson());
    return '(function(){try{'
        'if(!window.__aresAnnotate||!window.__aresAnnotate.checkCaptureReady)return JSON.stringify({ok:false,ready:false});'
        'var res=window.__aresAnnotate.checkCaptureReady($captureId,$rectJson);'
        'return JSON.stringify(res||{ok:false,ready:false});'
        '}catch(e){return JSON.stringify({ok:false,ready:false,error:String(e)});}})()';
  }

  /// Restores saved pins and clears draft chrome after a region capture.
  static String buildEndCaptureCall() {
    return '(function(){try{'
        'if(window.__aresAnnotate)window.__aresAnnotate.endCapture();'
        'return JSON.stringify({ok:true});'
        '}catch(e){return JSON.stringify({ok:false,error:String(e)});}})()';
  }

  /// Single ES5 factory function constant `(function(doc, win) { ... })`.
  ///
  /// Exposed directly so unit tests can execute the exact injected source in
  /// Node against a fake DOM and fake bridge.
  static const String source = r'''(function (doc, win) {
  'use strict';

  // Guest-page overlay blue matching Desktop's ANNOTATE_BLUE (#2F80ED).
  var BLUE = 'rgb(47, 128, 237)';
  var FILL = 'rgba(47, 128, 237, 0.14)';
  var MARKER_SIZE = 22;
  var STROKE = '2px';
  var HTML_BUDGET = 600;
  var MAX_TEXT = 80;
  var MAX_SELECTOR = 180;
  var MAX_CSS_VALUE = 80;
  var MAX_QUEUE = 20;
  var CROP_PAD = 12;
  var MAX_SCAN_NODES = 10000;
  var MAX_SHADOW_DEPTH = 8;
  var SECRET_NAME = /key|token|secret|password|auth|session|credential/;
  var SECRET_AC_TOKENS = {
    'current-password': true,
    'new-password': true,
    'one-time-code': true,
    'cc-number': true,
    'cc-csc': true
  };
  var OPAQUE_TAGS = {
    'iframe': true,
    'frame': true,
    'embed': true,
    'object': true
  };
  var CSS_KEYS = [
    'color',
    'background-color',
    'font-size',
    'font-family',
    'font-weight',
    'line-height',
    'letter-spacing',
    'text-align',
    'display',
    'position',
    'width',
    'height',
    'max-width',
    'padding',
    'margin',
    'border',
    'border-radius',
    'box-shadow',
    'opacity',
    'overflow',
    'z-index',
    'transform',
    'flex-direction',
    'gap',
    'grid-template-columns',
    'justify-content',
    'align-items'
  ];

  var host = null;
  var shadow = null;
  var hoverBox = null;
  var draftBox = null;
  var marquee = null;
  var pinsLayer = null;
  var queued = [];
  var drag = null;
  var areaForced = false;
  var touchActive = false;
  var livePins = [];
  var raf = 0;
  var captureToken = 0;
  var captureReady = false;

  function setStyle(el, props) {
    if (!el || !el.style || !el.style.setProperty) return;
    for (var name in props) {
      if (Object.prototype.hasOwnProperty.call(props, name)) {
        el.style.setProperty(name, props[name]);
      }
    }
  }

  function clip(value, max) {
    var trimmed = String(value || '').replace(/\s+/g, ' ').trim();
    if (trimmed.length <= max) return trimmed;
    return trimmed.slice(0, max - 1) + '\u2026';
  }

  function emit(event) {
    if (queued.length >= MAX_QUEUE) {
      if (event.type === 'end') {
        queued[queued.length - 1] = event;
      }
      return;
    }
    queued.push(event);
  }

  function viewportWidthLimit() {
    return (win && typeof win.innerWidth === 'number' && isFinite(win.innerWidth) && win.innerWidth > 0)
      ? win.innerWidth
      : Infinity;
  }

  function viewportHeightLimit() {
    return (win && typeof win.innerHeight === 'number' && isFinite(win.innerHeight) && win.innerHeight > 0)
      ? win.innerHeight
      : Infinity;
  }

  function viewportMetrics() {
    var iw = (win && typeof win.innerWidth === 'number' && isFinite(win.innerWidth)) ? win.innerWidth : null;
    var ih = (win && typeof win.innerHeight === 'number' && isFinite(win.innerHeight)) ? win.innerHeight : null;
    var dpr = (win && typeof win.devicePixelRatio === 'number' && isFinite(win.devicePixelRatio)) ? win.devicePixelRatio : null;
    var vv = win && win.visualViewport ? win.visualViewport : null;
    var vvScale = vv && typeof vv.scale === 'number' && isFinite(vv.scale) ? vv.scale : 1;
    var vvOffLeft = vv && typeof vv.offsetLeft === 'number' && isFinite(vv.offsetLeft) ? vv.offsetLeft : 0;
    var vvOffTop = vv && typeof vv.offsetTop === 'number' && isFinite(vv.offsetTop) ? vv.offsetTop : 0;
    var vvWidth = vv && typeof vv.width === 'number' && isFinite(vv.width) ? vv.width : iw;
    var vvHeight = vv && typeof vv.height === 'number' && isFinite(vv.height) ? vv.height : ih;
    return {
      innerWidth: iw,
      innerHeight: ih,
      devicePixelRatio: dpr,
      visualViewportScale: vvScale,
      visualViewportOffsetLeft: vvOffLeft,
      visualViewportOffsetTop: vvOffTop,
      visualViewportWidth: vvWidth,
      visualViewportHeight: vvHeight
    };
  }

  function intersectViewportRect(r) {
    if (!r || typeof r.x !== 'number' || typeof r.y !== 'number' ||
        typeof r.width !== 'number' || typeof r.height !== 'number') {
      return null;
    }
    if (!isFinite(r.x) || !isFinite(r.y) || !isFinite(r.width) || !isFinite(r.height)) {
      return null;
    }
    if (r.width <= 0 || r.height <= 0) return null;
    var right = r.x + r.width;
    var bottom = r.y + r.height;
    if (!isFinite(right) || !isFinite(bottom)) return null;
    var left = r.x < 0 ? 0 : r.x;
    var top = r.y < 0 ? 0 : r.y;
    var vw = viewportWidthLimit();
    var vh = viewportHeightLimit();
    if (right > vw) right = vw;
    if (bottom > vh) bottom = vh;
    var w = right - left;
    var h = bottom - top;
    if (w < 1 || h < 1) return null;
    return { x: left, y: top, width: w, height: h };
  }

  function padViewportRect(rect, pad) {
    var base = intersectViewportRect(rect);
    if (!base) return null;
    var p = (typeof pad === 'number' && isFinite(pad) && pad > 0) ? pad : 0;
    var left = Math.max(0, base.x - p);
    var top = Math.max(0, base.y - p);
    var right = Math.min(viewportWidthLimit(), base.x + base.width + p);
    var bottom = Math.min(viewportHeightLimit(), base.y + base.height + p);
    var w = right - left;
    var h = bottom - top;
    if (w < 1 || h < 1) return null;
    return { x: left, y: top, width: w, height: h };
  }

  function rawBox(el) {
    if (!el || typeof el.getBoundingClientRect !== 'function') return null;
    var r = el.getBoundingClientRect();
    if (!r || !isFinite(r.left) || !isFinite(r.top) || !isFinite(r.width) || !isFinite(r.height)) {
      return null;
    }
    if (r.width <= 0 || r.height <= 0) return null;
    return { x: r.left, y: r.top, width: r.width, height: r.height };
  }

  function box(el) {
    var raw = rawBox(el);
    if (!raw) return null;
    return intersectViewportRect(raw);
  }

  function pageOffset() {
    var scrolling = doc.scrollingElement || doc.documentElement || {};
    return {
      x: (win && typeof win.scrollX === 'number') ? win.scrollX : (scrolling.scrollLeft || 0),
      y: (win && typeof win.scrollY === 'number') ? win.scrollY : (scrolling.scrollTop || 0)
    };
  }

  function toPage(rect) {
    var off = pageOffset();
    return {
      x: rect.x + off.x,
      y: rect.y + off.y,
      width: rect.width,
      height: rect.height
    };
  }

  function toView(pageRect) {
    var off = pageOffset();
    return {
      x: pageRect.x - off.x,
      y: pageRect.y - off.y,
      width: pageRect.width,
      height: pageRect.height
    };
  }

  function cssEscape(value) {
    value = String(value || '');
    if (win && win.CSS && typeof win.CSS.escape === 'function') {
      return win.CSS.escape(value);
    }
    return value.replace(/([^\w-])/g, '\\$1');
  }

  function canScroll(node, axis) {
    if (!win || !win.getComputedStyle || !node) return false;
    var st = win.getComputedStyle(node);
    if (!st) return false;
    var overflow = axis === 'y' ? st.overflowY : st.overflowX;
    if (overflow !== 'auto' && overflow !== 'scroll' && overflow !== 'overlay') {
      return false;
    }
    return axis === 'y'
      ? node.scrollHeight > node.clientHeight + 1
      : node.scrollWidth > node.clientWidth + 1;
  }

  function cssPath(el) {
    var parts = [];
    var node = el;
    while (node && node.nodeType === 1 && parts.length < 5) {
      var tag = String(node.tagName || 'div').toLowerCase();
      if (node.id) {
        parts.unshift('#' + cssEscape(node.id));
        break;
      }
      var clsRaw = (node.getAttribute && node.getAttribute('class')) || '';
      var clsList = String(clsRaw).trim().split(/\s+/).filter(Boolean).slice(0, 2);
      var cls = '';
      for (var c = 0; c < clsList.length; c++) {
        cls += '.' + cssEscape(clsList[c]);
      }
      var sel = tag + cls;
      var parent = node.parentElement;
      if (parent && parent.children) {
        var same = [];
        for (var i = 0; i < parent.children.length; i++) {
          if (parent.children[i].tagName === node.tagName) {
            same.push(parent.children[i]);
          }
        }
        if (same.length > 1) {
          sel += ':nth-of-type(' + (same.indexOf(node) + 1) + ')';
        }
      }
      parts.unshift(sel);
      node = parent;
      if (node && (node === doc.documentElement || tag === 'body')) {
        break;
      }
    }
    return clip(parts.join('>'), MAX_SELECTOR);
  }

  function readCss(el) {
    var out = {};
    var computed = win && win.getComputedStyle ? win.getComputedStyle(el) : null;
    if (!computed) return out;
    for (var i = 0; i < CSS_KEYS.length; i++) {
      var key = CSS_KEYS[i];
      var val = '';
      if (typeof computed.getPropertyValue === 'function') {
        val = String(computed.getPropertyValue(key) || '').trim();
      } else if (computed[key] !== undefined) {
        val = String(computed[key] || '').trim();
      }
      if (!val || val === 'normal' || val === 'none' || val === 'auto' || val === '0px') {
        continue;
      }
      out[key] = clip(val, MAX_CSS_VALUE);
    }
    return out;
  }

  function looksSecret(value) {
    return SECRET_NAME.test(String(value || '').toLowerCase());
  }

  function hasSecretAutocomplete(ac) {
    var raw = String(ac || '').toLowerCase().trim();
    if (!raw) return false;
    if (looksSecret(raw)) return true;
    var parts = raw.split(/\s+/);
    for (var i = 0; i < parts.length; i++) {
      var tok = parts[i];
      if (!tok) continue;
      if (SECRET_AC_TOKENS[tok] || tok.indexOf('cc-exp') === 0) {
        return true;
      }
    }
    return false;
  }

  function isOwnOverlayHost(node) {
    if (!node) return false;
    if (node === host) return true;
    var tag = node.tagName ? String(node.tagName).toLowerCase() : '';
    return tag === 'ares-annotate';
  }

  function isOpaqueOrUninspectableNode(node) {
    if (!node || !node.tagName || isOwnOverlayHost(node)) return false;
    var tag = String(node.tagName).toLowerCase();
    if (OPAQUE_TAGS[tag]) return true;
    // Custom elements (hyphenated tag names) may attach closed shadow roots or
    // paint secret inputs without exposing inspectable light DOM controls.
    if (tag.indexOf('-') !== -1) return true;
    if (node.shadowRoot) return true;
    return false;
  }

  function isSecretControl(node) {
    if (!node || !node.tagName || isOwnOverlayHost(node)) return false;
    var tag = String(node.tagName).toLowerCase();
    var type = String((node.getAttribute && node.getAttribute('type')) || node.type || '').toLowerCase();
    if (tag === 'input' && (type === 'password' || type === 'hidden')) {
      return true;
    }
    if (tag === 'input' || tag === 'textarea' || tag === 'select') {
      return (
        looksSecret((node.getAttribute && node.getAttribute('name')) || '') ||
        looksSecret(node.id || '') ||
        hasSecretAutocomplete((node.getAttribute && node.getAttribute('autocomplete')) || '')
      );
    }
    return !!(node.hasAttribute && node.hasAttribute('data-secret'));
  }

  function isNodeVisiblyRendered(node) {
    if (win && win.getComputedStyle) {
      var st = win.getComputedStyle(node);
      if (st && (st.display === 'none' || st.visibility === 'hidden' || st.opacity === '0')) {
        return false;
      }
    }
    return true;
  }

  function isVisibleSecretControl(node) {
    if (!isSecretControl(node)) return false;
    var tag = String(node.tagName || '').toLowerCase();
    var type = String((node.getAttribute && node.getAttribute('type')) || node.type || '').toLowerCase();
    if (tag === 'input' && type === 'hidden') return false;
    return isNodeVisiblyRendered(node);
  }

  function clearControlValue(node) {
    var tag = String(node.tagName || '').toLowerCase();
    if (tag === 'input' || tag === 'select') {
      try { node.value = '[redacted]'; } catch (e) {}
      if (node.setAttribute) node.setAttribute('value', '[redacted]');
    }
    if (tag === 'textarea') {
      try { node.value = '[redacted]'; } catch (e) {}
      node.textContent = '[redacted]';
    }
    if (node.hasAttribute && node.hasAttribute('data-secret') &&
        tag !== 'input' && tag !== 'textarea' && tag !== 'select') {
      node.textContent = '[redacted]';
    }
  }

  function attrNamesOf(node) {
    if (typeof node.getAttributeNames === 'function') {
      return node.getAttributeNames();
    }
    var out = [];
    if (node.attributes && typeof node.attributes.length === 'number') {
      for (var i = 0; i < node.attributes.length; i++) {
        if (node.attributes[i] && node.attributes[i].name) {
          out.push(node.attributes[i].name);
        }
      }
    }
    return out;
  }

  function redactClone(el) {
    var clone = null;
    try {
      clone = el.cloneNode(true);
    } catch (e) {
      return null;
    }
    var nodes = [clone];
    if (clone && typeof clone.querySelectorAll === 'function') {
      var nested = clone.querySelectorAll('*');
      for (var i = 0; i < nested.length; i++) {
        nodes.push(nested[i]);
      }
    }
    for (var n = 0; n < nodes.length; n++) {
      var node = nodes[n];
      var names = attrNamesOf(node);
      for (var a = 0; a < names.length; a++) {
        if (looksSecret(names[a]) && node.setAttribute) {
          node.setAttribute(names[a], '[redacted]');
        }
      }
      if (isSecretControl(node)) {
        clearControlValue(node);
      }
    }
    return clone;
  }

  function rectsOverlap(a, b) {
    return (
      a.x < b.x + b.width &&
      a.x + a.width > b.x &&
      a.y < b.y + b.height &&
      a.y + a.height > b.y
    );
  }

  function visibleRectOverlaps(node, targetRect) {
    if (!isNodeVisiblyRendered(node)) return false;
    var nr = rawBox(node);
    if (!nr) return false;
    return rectsOverlap(targetRect, nr);
  }

  function scanTreeForSecretOrOpaque(rootNode, padded, state, shadowDepth) {
    if (!rootNode) return false;
    if (shadowDepth > MAX_SHADOW_DEPTH) return true;
    var stack = [];
    if (rootNode.children && typeof rootNode.children.length === 'number') {
      for (var c = rootNode.children.length - 1; c >= 0; c--) {
        stack.push(rootNode.children[c]);
      }
    } else if (typeof rootNode.querySelectorAll === 'function') {
      var all = rootNode.querySelectorAll('*');
      for (var q = all.length - 1; q >= 0; q--) {
        stack.push(all[q]);
      }
    }

    while (stack.length > 0) {
      if (state.visited >= MAX_SCAN_NODES) {
        // Fail closed when DOM is too large to inspect safely within budget.
        return true;
      }
      var node = stack.pop();
      if (!node || isOwnOverlayHost(node)) continue;
      state.visited++;

      if (isOpaqueOrUninspectableNode(node)) {
        if (visibleRectOverlaps(node, padded)) {
          return true;
        }
      }
      if (isVisibleSecretControl(node)) {
        if (visibleRectOverlaps(node, padded)) {
          return true;
        }
      }
      if (node.shadowRoot) {
        if (scanTreeForSecretOrOpaque(node.shadowRoot, padded, state, shadowDepth + 1)) {
          return true;
        }
      }
      if (node.children && typeof node.children.length === 'number') {
        for (var i = node.children.length - 1; i >= 0; i--) {
          stack.push(node.children[i]);
        }
      }
    }
    return false;
  }

  function rectCoversSecret(rect, prePadded) {
    var padded = prePadded || padViewportRect(rect, CROP_PAD);
    if (!padded) return true;
    var state = { visited: 0 };
    if (doc.documentElement) {
      if (scanTreeForSecretOrOpaque(doc.documentElement, padded, state, 0)) {
        return true;
      }
    }
    if (state.visited === 0 && typeof doc.querySelectorAll === 'function') {
      var candidates = doc.querySelectorAll('input, textarea, select, [data-secret], iframe, frame, embed, object');
      for (var i = 0; i < candidates.length; i++) {
        var node = candidates[i];
        if (isOwnOverlayHost(node)) continue;
        if ((isVisibleSecretControl(node) || isOpaqueOrUninspectableNode(node)) &&
            visibleRectOverlaps(node, padded)) {
          return true;
        }
      }
    }
    return false;
  }

  function budgetHtml(html) {
    html = String(html || '');
    if (html.length <= HTML_BUDGET) return html;
    return html.slice(0, HTML_BUDGET - 1) + '\u2026';
  }

  function identityOf(el) {
    var clone = redactClone(el);
    var rawHtml = clone && typeof clone.outerHTML === 'string' ? clone.outerHTML : '';
    var rawText = clone ? String(clone.textContent || '').replace(/\s+/g, ' ').trim() : '';
    return {
      tag: String(el.tagName || 'div').toLowerCase(),
      selector: cssPath(el),
      text: clip(rawText, MAX_TEXT),
      html: budgetHtml(rawHtml),
      css: readCss(el)
    };
  }

  function underPoint(x, y) {
    if (typeof doc.elementFromPoint !== 'function') return null;
    if (!host) return doc.elementFromPoint(x, y);
    var prev = host.style && host.style.getPropertyValue
      ? host.style.getPropertyValue('pointer-events')
      : 'auto';
    setStyle(host, { 'pointer-events': 'none' });
    var hit = doc.elementFromPoint(x, y);
    setStyle(host, { 'pointer-events': prev || 'auto' });
    if (!hit || hit === host || hit === doc.documentElement || hit === doc.body) {
      return null;
    }
    return hit;
  }

  function place(el, rect) {
    if (!el || !rect) return;
    setStyle(el, {
      'left': rect.x + 'px',
      'top': rect.y + 'px',
      'width': Math.max(1, rect.width) + 'px',
      'height': Math.max(1, rect.height) + 'px'
    });
  }

  function paintOutline(el, heavy) {
    setStyle(el, {
      'background': heavy ? FILL : 'transparent',
      'border': STROKE + ' solid ' + BLUE,
      'border-radius': '4px',
      'box-shadow': heavy
        ? '0 0 0 1px ' + BLUE + ', 0 8px 24px rgba(15, 23, 42, 0.18)'
        : '0 0 0 1px ' + BLUE,
      'box-sizing': 'border-box',
      'pointer-events': 'none',
      'position': 'fixed'
    });
  }

  function makeMarker(number) {
    var mark = doc.createElement('div');
    mark.setAttribute('data-annotate-marker', String(number));
    mark.textContent = String(number);
    setStyle(mark, {
      'align-items': 'center',
      'background': BLUE,
      'border': '2px solid #fff',
      'border-radius': '999px',
      'box-shadow': '0 2px 8px rgba(15, 23, 42, 0.28)',
      'color': '#fff',
      'display': 'flex',
      'font-family': "-apple-system, 'Segoe UI', sans-serif",
      'font-size': '11px',
      'font-weight': '700',
      'height': MARKER_SIZE + 'px',
      'justify-content': 'center',
      'left': (-MARKER_SIZE / 2) + 'px',
      'letter-spacing': '0',
      'line-height': '1',
      'pointer-events': 'none',
      'position': 'absolute',
      'top': (-MARKER_SIZE / 2) + 'px',
      'width': MARKER_SIZE + 'px',
      'z-index': '2'
    });
    return mark;
  }

  function relocate() {
    for (var i = 0; i < livePins.length; i++) {
      var pin = livePins[i];
      if (pin.el && pin.el.isConnected) {
        var currentRaw = rawBox(pin.el);
        var currentView = box(pin.el);
        if (currentRaw) {
          pin.page = toPage(currentRaw);
        }
        if (currentView) {
          setStyle(pin.wrap, { 'display': 'block' });
          place(pin.wrap, currentView);
        } else {
          setStyle(pin.wrap, { 'display': 'none' });
        }
      } else {
        var viewRect = intersectViewportRect(toView(pin.page));
        if (viewRect) {
          setStyle(pin.wrap, { 'display': 'block' });
          place(pin.wrap, viewRect);
        } else {
          setStyle(pin.wrap, { 'display': 'none' });
        }
      }
    }
  }

  function loop() {
    if (!host || !host.isConnected) {
      raf = 0;
      return;
    }
    relocate();
    if (win && typeof win.requestAnimationFrame === 'function') {
      raf = win.requestAnimationFrame(loop);
    }
  }

  function ensureLoop() {
    if (win && typeof win.requestAnimationFrame === 'function' && !raf) {
      raf = win.requestAnimationFrame(loop);
    }
  }

  function ensure() {
    if (host && shadow && hoverBox && draftBox && marquee && pinsLayer) {
      return;
    }
    if (doc.querySelectorAll) {
      var stale = doc.querySelectorAll('ares-annotate');
      for (var i = 0; i < stale.length; i++) {
        if (stale[i].remove) stale[i].remove();
      }
    }
    host = doc.createElement('ares-annotate');
    host.setAttribute('aria-hidden', 'true');
    host.setAttribute('data-annotate-host', 'true');
    setStyle(host, {
      'background': 'transparent',
      'border': '0',
      'cursor': 'crosshair',
      'display': 'block',
      'height': '100%',
      'inset': '0',
      'margin': '0',
      'overflow': 'visible',
      'padding': '0',
      'pointer-events': 'auto',
      'position': 'fixed',
      'touch-action': 'none',
      'user-select': 'none',
      'width': '100%',
      'z-index': '2147483000'
    });
    shadow = host.attachShadow ? host.attachShadow({ mode: 'closed' }) : host;

    hoverBox = doc.createElement('div');
    hoverBox.setAttribute('data-annotate-outline', 'hover');
    paintOutline(hoverBox, false);
    setStyle(hoverBox, { 'display': 'none', 'opacity': '0.85' });

    draftBox = doc.createElement('div');
    draftBox.setAttribute('data-annotate-outline', 'draft');
    paintOutline(draftBox, true);
    setStyle(draftBox, { 'display': 'none' });

    marquee = doc.createElement('div');
    marquee.setAttribute('data-annotate-marquee', 'true');
    setStyle(marquee, {
      'background': FILL,
      'border': '1.5px dashed ' + BLUE,
      'border-radius': '2px',
      'display': 'none',
      'pointer-events': 'none',
      'position': 'fixed'
    });

    pinsLayer = doc.createElement('div');
    setStyle(pinsLayer, { 'inset': '0', 'pointer-events': 'none', 'position': 'fixed' });

    shadow.appendChild(hoverBox);
    shadow.appendChild(draftBox);
    shadow.appendChild(marquee);
    shadow.appendChild(pinsLayer);
    if (doc.documentElement && doc.documentElement.appendChild) {
      doc.documentElement.appendChild(host);
    }
  }

  function finishPick(start, endX, endY, forcedArea) {
    if (!start || !isFinite(start.x) || !isFinite(start.y) || !isFinite(endX) || !isFinite(endY)) {
      return;
    }
    var width = Math.abs(endX - start.x);
    var height = Math.abs(endY - start.y);
    var isArea = forcedArea || width > 8 || height > 8;
    if (marquee) setStyle(marquee, { 'display': 'none' });

    if (isArea) {
      var areaRect = intersectViewportRect({
        x: Math.min(start.x, endX),
        y: Math.min(start.y, endY),
        width: Math.max(8, width),
        height: Math.max(8, height)
      });
      if (!areaRect) return;
      emit({
        type: 'pick-area',
        rect: areaRect,
        coversSecret: rectCoversSecret(areaRect)
      });
      return;
    }

    var hit = underPoint(endX, endY);
    if (!hit) return;
    var elRect = box(hit);
    if (!elRect) return;
    emit({
      type: 'pick-element',
      rect: elRect,
      identity: identityOf(hit),
      coversSecret: isVisibleSecretControl(hit) || isOpaqueOrUninspectableNode(hit) || rectCoversSecret(elRect)
    });
  }

  function onMouseDown(event) {
    if (touchActive) return;
    if (event.button !== 0) return;
    if (event.preventDefault) event.preventDefault();
    if (event.stopPropagation) event.stopPropagation();
    drag = { x: event.clientX, y: event.clientY };
    areaForced = !!event.shiftKey;
  }

  function onMouseMove(event) {
    if (touchActive || !hoverBox) return;
    if (drag && marquee) {
      var x = Math.min(drag.x, event.clientX);
      var y = Math.min(drag.y, event.clientY);
      var w = Math.abs(event.clientX - drag.x);
      var h = Math.abs(event.clientY - drag.y);
      setStyle(marquee, { 'display': 'block' });
      place(marquee, { x: x, y: y, width: w, height: h });
      setStyle(hoverBox, { 'display': 'none' });
      return;
    }
    var hit = underPoint(event.clientX, event.clientY);
    if (!hit) {
      setStyle(hoverBox, { 'display': 'none' });
      return;
    }
    var hitRect = box(hit);
    if (!hitRect) {
      setStyle(hoverBox, { 'display': 'none' });
      return;
    }
    setStyle(hoverBox, { 'display': 'block' });
    place(hoverBox, hitRect);
  }

  function onMouseUp(event) {
    if (touchActive || !drag) return;
    if (event.preventDefault) event.preventDefault();
    if (event.stopPropagation) event.stopPropagation();
    var start = drag;
    var forced = areaForced;
    drag = null;
    areaForced = false;
    finishPick(start, event.clientX, event.clientY, forced);
  }

  function onTouchStart(event) {
    if (!event.touches || event.touches.length !== 1) return;
    touchActive = true;
    if (event.preventDefault) event.preventDefault();
    if (event.stopPropagation) event.stopPropagation();
    var t = event.touches[0];
    drag = { x: t.clientX, y: t.clientY };
    areaForced = false;
  }

  function onTouchMove(event) {
    if (!drag || !event.touches || event.touches.length !== 1) return;
    if (event.preventDefault) event.preventDefault();
    if (event.stopPropagation) event.stopPropagation();
    var t = event.touches[0];
    if (marquee) {
      var x = Math.min(drag.x, t.clientX);
      var y = Math.min(drag.y, t.clientY);
      var w = Math.abs(t.clientX - drag.x);
      var h = Math.abs(t.clientY - drag.y);
      if (w > 8 || h > 8) {
        setStyle(marquee, { 'display': 'block' });
        place(marquee, { x: x, y: y, width: w, height: h });
      }
    }
  }

  function onTouchEnd(event) {
    if (!drag) {
      touchActive = false;
      return;
    }
    if (event.preventDefault) event.preventDefault();
    if (event.stopPropagation) event.stopPropagation();
    var start = drag;
    drag = null;
    var t = (event.changedTouches && event.changedTouches[0]) || start;
    finishPick(start, t.clientX, t.clientY, false);
    touchActive = false;
  }

  function onTouchCancel() {
    drag = null;
    touchActive = false;
    if (marquee) setStyle(marquee, { 'display': 'none' });
  }

  function onWheel(event) {
    if (event.preventDefault) event.preventDefault();
    if (host) setStyle(host, { 'pointer-events': 'none' });
    var under = typeof doc.elementFromPoint === 'function'
      ? doc.elementFromPoint(event.clientX, event.clientY)
      : null;
    if (host) setStyle(host, { 'pointer-events': 'auto' });
    var scroller = under;
    while (scroller) {
      if (canScroll(scroller, 'y') || canScroll(scroller, 'x')) {
        scroller.scrollTop += event.deltaY || 0;
        scroller.scrollLeft += event.deltaX || 0;
        relocate();
        return;
      }
      scroller = scroller.parentElement;
    }
    if (win && typeof win.scrollBy === 'function') {
      win.scrollBy(event.deltaX || 0, event.deltaY || 0);
    }
    relocate();
  }

  function onKey(event) {
    if (event.key === 'Escape') {
      if (event.preventDefault) event.preventDefault();
      emit({ type: 'end' });
    }
  }

  function bind() {
    if (!host || !host.addEventListener) return;
    host.addEventListener('mousedown', onMouseDown, true);
    host.addEventListener('mousemove', onMouseMove, true);
    host.addEventListener('mouseup', onMouseUp, true);
    host.addEventListener('touchstart', onTouchStart, { passive: false });
    host.addEventListener('touchmove', onTouchMove, { passive: false });
    host.addEventListener('touchend', onTouchEnd, { passive: false });
    host.addEventListener('touchcancel', onTouchCancel, true);
    host.addEventListener('wheel', onWheel, { passive: false });
    if (win && win.addEventListener) {
      win.addEventListener('keydown', onKey, true);
      win.addEventListener('scroll', relocate, true);
      win.addEventListener('resize', relocate);
    }
    if (doc.addEventListener) {
      doc.addEventListener('scroll', relocate, true);
    }
  }

  function unbind() {
    if (host && host.removeEventListener) {
      host.removeEventListener('mousedown', onMouseDown, true);
      host.removeEventListener('mousemove', onMouseMove, true);
      host.removeEventListener('mouseup', onMouseUp, true);
      host.removeEventListener('touchstart', onTouchStart);
      host.removeEventListener('touchmove', onTouchMove);
      host.removeEventListener('touchend', onTouchEnd);
      host.removeEventListener('touchcancel', onTouchCancel, true);
      host.removeEventListener('wheel', onWheel);
    }
    if (win && win.removeEventListener) {
      win.removeEventListener('keydown', onKey, true);
      win.removeEventListener('scroll', relocate, true);
      win.removeEventListener('resize', relocate);
    }
    if (doc.removeEventListener) {
      doc.removeEventListener('scroll', relocate, true);
    }
    if (win && raf && typeof win.cancelAnimationFrame === 'function') {
      win.cancelAnimationFrame(raf);
      raf = 0;
    }
  }

  function clearChildren(node) {
    if (!node) return;
    if (typeof node.replaceChildren === 'function') {
      node.replaceChildren();
      return;
    }
    while (node.firstChild) {
      node.removeChild(node.firstChild);
    }
    if (node.children && node.children.length) {
      node.children.length = 0;
    }
  }

  function showPins(pins) {
    ensure();
    if (!pinsLayer) return;
    var previous = livePins;
    clearChildren(pinsLayer);
    livePins = [];
    pins = Array.isArray(pins) ? pins.slice(0, MAX_QUEUE) : [];
    for (var i = 0; i < pins.length; i++) {
      var pin = pins[i];
      var el = null;
      for (var j = 0; j < previous.length; j++) {
        if (previous[j].number === pin.number && previous[j].el && previous[j].el.isConnected) {
          el = previous[j].el;
          break;
        }
      }
      if (!el && pin.selector && typeof doc.querySelector === 'function') {
        try { el = doc.querySelector(pin.selector); } catch (e) { el = null; }
      }
      var elRaw = el ? rawBox(el) : null;
      var elView = el ? box(el) : null;
      var pinRect = intersectViewportRect(pin.rect);
      if (!elRaw && !pinRect) continue;
      var page = elRaw ? toPage(elRaw) : toPage(pinRect);
      var wrap = doc.createElement('div');
      wrap.setAttribute('data-annotate-pin', String(pin.number));
      paintOutline(wrap, true);
      var initialView = elView || intersectViewportRect(toView(page));
      if (initialView) {
        place(wrap, initialView);
      } else {
        setStyle(wrap, { 'display': 'none' });
      }
      wrap.appendChild(makeMarker(pin.number));
      pinsLayer.appendChild(wrap);
      livePins.push({ el: el, number: pin.number, page: page, wrap: wrap });
    }
    ensureLoop();
  }

  function beginCapture(rect, number, captureId) {
    if (!host || !host.isConnected) {
      return { ok: false, error: 'not_installed' };
    }
    var validRect = intersectViewportRect(rect);
    if (!validRect) {
      return { ok: false, error: 'invalid_rect' };
    }
    var padded = padViewportRect(validRect, CROP_PAD);
    if (!padded) {
      return { ok: false, error: 'invalid_padded_rect' };
    }
    if (rectCoversSecret(validRect, padded)) {
      return { ok: false, coversSecret: true };
    }
    var token = (typeof captureId === 'number' && isFinite(captureId)) ? captureId : (captureToken + 1);
    captureToken = token;
    captureReady = false;
    if (pinsLayer) setStyle(pinsLayer, { 'display': 'none' });
    if (hoverBox) setStyle(hoverBox, { 'display': 'none' });
    if (draftBox) {
      clearChildren(draftBox);
      draftBox.appendChild(makeMarker(number));
      setStyle(draftBox, { 'display': 'block' });
      place(draftBox, validRect);
    }
    if (win && typeof win.requestAnimationFrame === 'function') {
      win.requestAnimationFrame(function () {
        if (captureToken !== token) return;
        win.requestAnimationFrame(function () {
          if (captureToken !== token) return;
          captureReady = true;
        });
      });
    }
    return {
      ok: true,
      captureId: token,
      ready: false,
      coversSecret: false,
      paddedRect: padded,
      viewport: viewportMetrics()
    };
  }

  function checkCaptureReady(captureId, rect) {
    if (!host || !host.isConnected) {
      return { ok: false, ready: false };
    }
    if (captureId !== captureToken) {
      return { ok: false, ready: false, stale: true };
    }
    if (!captureReady) {
      return { ok: true, captureId: captureToken, ready: false };
    }
    var validRect = intersectViewportRect(rect);
    var padded = validRect ? padViewportRect(validRect, CROP_PAD) : null;
    if (!validRect || !padded) {
      return { ok: false, ready: false, error: 'invalid_rect' };
    }
    var covers = rectCoversSecret(validRect, padded);
    return {
      ok: !covers,
      captureId: captureToken,
      ready: !covers,
      coversSecret: covers,
      paddedRect: padded,
      viewport: viewportMetrics()
    };
  }

  function endCapture() {
    captureToken++;
    captureReady = false;
    if (draftBox) setStyle(draftBox, { 'display': 'none' });
    if (pinsLayer) setStyle(pinsLayer, { 'display': 'block' });
  }

  function drain() {
    if (!queued.length) return [];
    var out = queued.slice(0, MAX_QUEUE);
    queued.length = 0;
    return out;
  }

  function teardown() {
    captureToken++;
    captureReady = false;
    unbind();
    if (host && host.remove) host.remove();
    host = null;
    shadow = null;
    hoverBox = null;
    draftBox = null;
    marquee = null;
    pinsLayer = null;
    drag = null;
    touchActive = false;
    livePins = [];
    queued.length = 0;
  }

  return {
    install: function () {
      ensure();
      bind();
      ensureLoop();
    },
    isInstalled: function () {
      return !!(host && host.isConnected);
    },
    showPins: showPins,
    beginCapture: beginCapture,
    checkCaptureReady: checkCaptureReady,
    endCapture: endCapture,
    drain: drain,
    relocate: relocate,
    getMarkerNumbers: function () {
      var out = [];
      for (var i = 0; i < livePins.length; i++) {
        out.push(livePins[i].number);
      }
      return out;
    },
    teardown: teardown
  };
})''';
}
