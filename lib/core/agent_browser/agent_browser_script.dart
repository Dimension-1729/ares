import 'dart:convert';

/// Self-contained, ES5-compatible injected script for the Ares Agent Browser.
///
/// Design invariants:
/// - No network access, no `eval` / `Function` of server-supplied code.
/// - Exposes NO Ares bridge object, credentials, gateway handles, or cookies;
///   only keeps the per-document element ref book in a non-enumerable property
///   on `document` (automatically retired on navigation).
/// - Closed Shadow DOM overlay for visual pointer flashes and persistent
///   annotations (`pin` / `hold` / `unpin` / `strobe`) so `querySelectorAll`
///   never sees overlay chrome, and CSP-safe per-property `style.setProperty`.
/// - Secret fields (`input[type=password]`, `autocomplete` containing
///   `current-password`, `new-password`, `one-time-code`, `cc-number`,
///   `cc-csc`, `cc-exp*`) are NEVER read (reported as `value: null, secret: true`)
///   and `type` into them is unconditionally refused.
///
/// Ref naming, visibility checks, re-bind affinity and delta shapes are adapted
/// from Hermes Agent's preview act engine (`apps/desktop/src/lib/preview-act/`,
/// MIT licence; see `NOTICE.md`).
abstract final class AgentBrowserScript {
  /// Builds an executable JS expression that installs the engine on the page
  /// if absent and invokes [op] (`"read"` or `"act"`) with [payload], returning
  /// a JSON string.
  static String buildCall(String op, Map<String, Object?> payload) {
    final opJson = jsonEncode(op);
    final payloadJson = jsonEncode(payload);
    return '(function(){try{var fn=$engineSource;return fn(document,window,$opJson,$payloadJson);}catch(e){return JSON.stringify({success:false,error:"script_error",message:String(e)});}})()';
  }

  /// Plain ES5 function expression `(function(doc, win, op, payload) { ... })`.
  /// Exposed directly so unit tests can also run it under Node against a DOM
  /// stub without a WebView.
  static const String engineSource = r'''(function (doc, win, op, payload) {
  'use strict';

  var STATE_KEY = '__aresPreviewBook';
  var MAX_READ = 24000;
  var MAX_ELEMENTS = 120;
  var MAX_MARKS = 200;
  var REBIND_BAR = 0.6;
  var SECRET_TOKENS = {
    'current-password': true,
    'new-password': true,
    'one-time-code': true,
    'cc-number': true,
    'cc-csc': true
  };

  function getState() {
    var s = doc[STATE_KEY];
    if (!s) {
      s = {
        url: '',
        book: [],
        coined: {},
        pins: [],
        transients: [],
        host: null,
        shadow: null,
        raf: 0
      };
      try {
        Object.defineProperty(doc, STATE_KEY, {
          value: s,
          enumerable: false,
          configurable: true,
          writable: true
        });
      } catch (e) {
        doc[STATE_KEY] = s;
      }
    }
    return s;
  }

  var state = getState();
  var here = doc.location ? String(doc.location.href || '') : '';
  var title = String(doc.title || '');

  function clampText(text, max) {
    text = String(text || '');
    return text.length > max ? text.slice(0, max - 1) + '\u2026' : text;
  }

  function cssEscape(value) {
    value = String(value || '');
    if (win && win.CSS && typeof win.CSS.escape === 'function') {
      return win.CSS.escape(value);
    }
    return value.replace(/["\\]/g, '\\$&');
  }

  function isSecretField(el) {
    if (!el || !el.tagName) return false;
    var tag = String(el.tagName).toUpperCase();
    if (tag === 'INPUT') {
      var t = String(el.getAttribute && el.getAttribute('type') || el.type || '').toLowerCase().trim();
      if (t === 'password') return true;
    }
    var ac = String(el.getAttribute && el.getAttribute('autocomplete') || '').toLowerCase().trim();
    if (!ac) return false;
    var parts = ac.split(/\s+/);
    for (var i = 0; i < parts.length; i++) {
      var tok = parts[i];
      if (!tok) continue;
      if (SECRET_TOKENS[tok] || tok.indexOf('cc-exp') === 0) {
        return true;
      }
    }
    return false;
  }

  function labelOf(el) {
    var secret = isSecretField(el);
    var aria = el.getAttribute ? el.getAttribute('aria-label') : null;
    if (aria) return clampText(aria, 80);

    var labelledBy = el.getAttribute ? el.getAttribute('aria-labelledby') : null;
    if (labelledBy && doc.getElementById) {
      var refEl = doc.getElementById(labelledBy);
      if (refEl) {
        var lt = String(refEl.textContent || '').trim().replace(/\s+/g, ' ');
        if (lt) return clampText(lt, 80);
      }
    }

    var tag = String(el.tagName || '').toLowerCase();
    if (tag === 'input' && el.id && doc.querySelector) {
      try {
        var forLabel = doc.querySelector('label[for="' + cssEscape(el.id) + '"]');
        if (forLabel) {
          var flt = String(forLabel.textContent || '').trim().replace(/\s+/g, ' ');
          if (flt) return clampText(flt, 80);
        }
      } catch (e) {}
    }

    if (tag !== 'input' && tag !== 'textarea' && tag !== 'select') {
      var text = String(el.textContent || '').trim().replace(/\s+/g, ' ');
      if (text) return clampText(text, 80);
    }

    var attrs = secret
      ? ['placeholder', 'title', 'alt', 'name']
      : ['placeholder', 'title', 'alt', 'name', 'value'];
    for (var i = 0; i < attrs.length; i++) {
      var v = el.getAttribute ? el.getAttribute(attrs[i]) : null;
      if (v) return clampText(v, 80);
    }
    if (secret) {
      var ac = el.getAttribute ? el.getAttribute('autocomplete') : '';
      return ac ? clampText(ac, 80) : 'password';
    }
    return '';
  }

  function valueOf(el) {
    if (isSecretField(el)) return null;
    var kind = String(el.type || '').toLowerCase();
    if (kind === 'checkbox' || kind === 'radio') {
      return el.checked ? 'checked' : 'unchecked';
    }
    var role = el.getAttribute ? (el.getAttribute('role') || '') : '';
    if (role === 'checkbox' || role === 'radio' || role === 'switch') {
      return el.getAttribute('aria-checked') === 'true' ? 'checked' : 'unchecked';
    }
    if (typeof el.value === 'string' && el.value) {
      return clampText(el.value, 60);
    }
    return '';
  }

  function stableOf(el) {
    return String(
      el.id ||
      (el.getAttribute && (el.getAttribute('data-testid') || el.getAttribute('name') || el.getAttribute('aria-label'))) ||
      ''
    );
  }

  function selectorFor(el) {
    if (el.id) return '#' + cssEscape(el.id);
    var testId = el.getAttribute ? el.getAttribute('data-testid') : null;
    return testId ? '[data-testid="' + cssEscape(testId) + '"]' : '';
  }

  function stemOf(role) {
    if (role === 'button' || role === 'summary') return 'btn';
    if (role === 'a' || role === 'link') return 'lnk';
    if (role === 'input:search' || role === 'searchbox') return 'srch';
    if (role === 'input:checkbox' || role === 'checkbox') return 'chk';
    if (role === 'input:radio' || role === 'radio') return 'rdo';
    if (role === 'select' || role === 'combobox') return 'sel';
    if (role === 'textarea') return 'txt';
    if (role === 'switch') return 'sw';
    if (role === 'tab') return 'tab';
    if (role === 'menuitem') return 'mi';
    if (role === 'option') return 'opt';
    return role.indexOf('input') === 0 || role === 'textbox' ? 'inp' : 'el';
  }

  function slug(name) {
    name = String(name || '');
    var out = '';
    var dash = false;
    for (var i = 0; i < name.length && out.length < 24; i++) {
      var ch = name.charAt(i);
      if (/[a-zA-Z0-9]/.test(ch)) {
        out += ch.toLowerCase();
        dash = false;
      } else if (!dash && out) {
        out += '-';
        dash = true;
      }
    }
    return out.replace(/-+$/, '');
  }

  function coin(coined, role, name) {
    var named = slug(name);
    var stem = stemOf(role) + (named ? '-' + named : '');
    var nth = coined[stem] || 0;
    coined[stem] = nth + 1;
    return nth ? stem + '-' + nth : stem;
  }

  function anchorOf(el) {
    if (!el.closest) return 'root';
    var near = el.closest(
      'main,nav,header,footer,aside,[role="main"],[role="navigation"],[role="banner"],' +
      '[role="contentinfo"],[role="complementary"],[role="search"],form[aria-label],section[aria-label]'
    );
    if (!near) return 'root';
    var named = near.getAttribute ? (near.getAttribute('aria-label') || '') : '';
    return String(near.tagName || '').toLowerCase() + (named ? '#' + slug(named) : '');
  }

  function alike(a, b) {
    if (!a || !b) return false;
    var one = String(a).toLowerCase().split(/\s+/).filter(Boolean);
    var two = String(b).toLowerCase().split(/\s+/).filter(Boolean);
    var both = 0;
    for (var i = 0; i < one.length; i++) {
      if (two.indexOf(one[i]) !== -1) both++;
    }
    var extra = 0;
    for (var j = 0; j < two.length; j++) {
      if (one.indexOf(two[j]) === -1) extra++;
    }
    var all = one.length + extra;
    return all > 0 && both / all >= 0.5;
  }

  function affinity(was, now) {
    if (was.role !== now.role) return 0;
    if (was.stable && now.stable) return was.stable === now.stable ? 1 : 0;
    var score = 0;
    if (was.name && was.name === now.name) score += 0.6;
    else if (alike(was.name, now.name)) score += 0.4;
    if (was.path && was.path === now.path) score += 0.3;
    return score;
  }

  function shifted(was, entry) {
    var off = !!entry.disabled;
    var isSec = !!entry.secret;
    var val = isSec ? null : (entry.value || '');
    if (was.label === entry.label && was.value === val && was.off === off && !!was.secret === isSec) {
      return null;
    }
    var moved = { ref: was.ref };
    if (was.label !== entry.label) moved.label = entry.label;
    if (!!was.secret !== isSec) {
      moved.secret = isSec;
      moved.value = isSec ? null : (entry.value || '');
    } else if (was.value !== val) {
      moved.value = isSec ? null : (entry.value || '');
    }
    if (was.off !== off) moved.disabled = off;
    return moved;
  }

  function shown(el) {
    if (typeof el.checkVisibility === 'function') {
      try {
        if (!el.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true })) {
          return false;
        }
      } catch (e) {}
    }
    var st = win && win.getComputedStyle ? win.getComputedStyle(el) : null;
    if (st) {
      if (st.display === 'none' || st.visibility === 'hidden' || st.opacity === '0') {
        return false;
      }
      if ((st.clip && st.clip !== 'auto') || String(st.clipPath || '').indexOf('inset(50%') !== -1) {
        return false;
      }
    }
    return true;
  }

  function visible(el) {
    if (!shown(el)) return false;
    if (el.closest && el.closest('[aria-hidden="true"], [inert]')) return false;
    if (typeof el.getBoundingClientRect === 'function') {
      var rect = el.getBoundingClientRect();
      if (rect.right <= 0 || rect.bottom <= 0) return false;
      if (rect.width < 3 || rect.height < 3) return false;
      var midX = rect.left + rect.width / 2;
      var midY = rect.top + rect.height / 2;
      if (typeof doc.elementFromPoint === 'function' && win &&
          midX >= 0 && midY >= 0 && midX < win.innerWidth && midY < win.innerHeight) {
        var over = doc.elementFromPoint(midX, midY);
        if (over && !(over === el || (el.contains && el.contains(over)) || (over.contains && over.contains(el)))) {
          return false;
        }
      }
    }
    return true;
  }

  function onScreen(el) {
    if (!win || typeof el.getBoundingClientRect !== 'function') return false;
    var box = el.getBoundingClientRect();
    if (box.right <= 0 || box.bottom <= 0 || box.left >= win.innerWidth || box.top >= win.innerHeight) {
      return false;
    }
    return !(box.width >= win.innerWidth * 0.95 && box.height >= win.innerHeight * 0.9);
  }

  function docContains(el) {
    if (!el) return false;
    if (doc.contains) return doc.contains(el);
    return !!el.isConnected;
  }

  // ── Overlay (closed shadow DOM, CSP-safe per-property styles) ─────────────

  function setStyle(el, props) {
    if (!el || !el.style || !el.style.setProperty) return;
    for (var k in props) {
      if (Object.prototype.hasOwnProperty.call(props, k)) {
        el.style.setProperty(k, props[k]);
      }
    }
  }

  function ensureOverlay() {
    if (!doc.documentElement || typeof doc.createElement !== 'function') return null;
    if (state.host && docContains(state.host) && state.shadow) return state.shadow;
    try {
      var host = doc.createElement('ares-watch');
      host.setAttribute('aria-hidden', 'true');
      try { host.setAttribute('popover', 'manual'); } catch (e) {}
      setStyle(host, {
        'background': 'transparent',
        'border': '0',
        'display': 'block',
        'height': '100%',
        'inset': '0',
        'margin': '0',
        'overflow': 'visible',
        'padding': '0',
        'pointer-events': 'none',
        'position': 'fixed',
        'user-select': 'none',
        'width': '100%',
        'z-index': '2147483647'
      });
      var shadow = host.attachShadow ? host.attachShadow({ mode: 'closed' }) : host;
      doc.documentElement.appendChild(host);
      if (typeof host.showPopover === 'function') {
        try { host.showPopover(); } catch (e) {}
      }
      state.host = host;
      state.shadow = shadow;
      return shadow;
    } catch (e) {
      return null;
    }
  }

  function buildMarkBox(el, label, color, persistent) {
    var shadow = ensureOverlay();
    if (!shadow) return null;
    var box = doc.createElement('div');
    setStyle(box, {
      'border': (persistent ? '2px' : '2px') + ' solid ' + color,
      'border-radius': '4px',
      'box-sizing': 'border-box',
      'left': '0',
      'pointer-events': 'none',
      'position': 'fixed',
      'top': '0',
      'background': persistent ? 'rgba(236, 0, 140, 0.06)' : 'rgba(59, 130, 246, 0.14)'
    });
    if (label) {
      var tag = doc.createElement('div');
      tag.textContent = clampText(label, 32);
      setStyle(tag, {
        'background': color,
        'bottom': '100%',
        'color': '#FFFFFF',
        'font-family': "-apple-system, 'Helvetica Neue', Arial, sans-serif",
        'font-size': '10px',
        'font-weight': '700',
        'left': '0',
        'line-height': '1.3',
        'max-width': '180px',
        'overflow': 'hidden',
        'padding': '1px 5px',
        'pointer-events': 'none',
        'position': 'absolute',
        'white-space': 'nowrap'
      });
      box.appendChild(tag);
    }
    shadow.appendChild(box);
    return { el: el, box: box, persistent: persistent };
  }

  function positionMark(m) {
    if (!m || !m.el || !m.box || typeof m.el.getBoundingClientRect !== 'function') return false;
    if (!docContains(m.el)) {
      if (m.box.remove) m.box.remove();
      return false;
    }
    var r = m.el.getBoundingClientRect();
    setStyle(m.box, {
      'transform': 'translate3d(' + Math.round(r.left - 2) + 'px,' + Math.round(r.top - 2) + 'px,0)',
      'width': Math.max(4, Math.round(r.width + 4)) + 'px',
      'height': Math.max(4, Math.round(r.height + 4)) + 'px'
    });
    return true;
  }

  function scheduleTrack() {
    if (!win || typeof win.requestAnimationFrame !== 'function') return;
    if (state.raf) return;
    function tick() {
      var keptPins = [];
      for (var i = 0; i < state.pins.length; i++) {
        if (positionMark(state.pins[i])) keptPins.push(state.pins[i]);
      }
      state.pins = keptPins;

      var keptTrans = [];
      for (var j = 0; j < state.transients.length; j++) {
        if (positionMark(state.transients[j])) keptTrans.push(state.transients[j]);
      }
      state.transients = keptTrans;

      if (state.pins.length || state.transients.length) {
        state.raf = win.requestAnimationFrame(tick);
      } else {
        state.raf = 0;
      }
    }
    state.raf = win.requestAnimationFrame(tick);
  }

  function flashElement(el, label, durationMs) {
    if (!el) return;
    var m = buildMarkBox(el, label || '', '#3B82F6', false);
    if (!m) return;
    positionMark(m);
    state.transients.push(m);
    scheduleTrack();
    if (win && typeof win.setTimeout === 'function') {
      win.setTimeout(function () {
        if (m.box && m.box.remove) m.box.remove();
        var idx = state.transients.indexOf(m);
        if (idx !== -1) state.transients.splice(idx, 1);
      }, durationMs || 900);
    }
  }

  function pinElement(el, label) {
    unpinElement(el);
    var m = buildMarkBox(el, label || '', '#EC008C', true);
    if (!m) return;
    positionMark(m);
    state.pins.push(m);
    scheduleTrack();
  }

  function unpinElement(el) {
    var next = [];
    for (var i = 0; i < state.pins.length; i++) {
      if (!el || state.pins[i].el === el) {
        if (state.pins[i].box && state.pins[i].box.remove) state.pins[i].box.remove();
      } else {
        next.push(state.pins[i]);
      }
    }
    state.pins = next;
  }

  function clearAllMarks() {
    unpinElement(null);
    for (var i = 0; i < state.transients.length; i++) {
      if (state.transients[i].box && state.transients[i].box.remove) {
        state.transients[i].box.remove();
      }
    }
    state.transients = [];
  }

  // Clear stale pins if URL changed (SPA navigation).
  if (state.url && state.url !== here) {
    clearAllMarks();
  }

  // ── Read operation ────────────────────────────────────────────────────────

  if (op === 'read') {
    var bodyText = '';
    if (doc.body) {
      if (typeof doc.body.innerText === 'string') {
        bodyText = doc.body.innerText;
      } else {
        bodyText = String(doc.body.textContent || '');
      }
    }
    var total = bodyText.length;
    var start = typeof payload.start === 'number' ? Math.floor(payload.start) : 0;
    if (start < 0) start = 0;
    if (start > total) start = total;
    var count = typeof payload.count === 'number' ? Math.floor(payload.count) : MAX_READ;
    if (count < 1) count = 1;
    if (count > MAX_READ) count = MAX_READ;
    var end = start + count;
    if (end > total) end = total;
    return JSON.stringify({
      kind: 'url',
      url: here,
      title: title,
      text: bodyText.slice(start, end),
      start: start,
      end: end,
      total_chars: total
    });
  }

  // ── Inventory & resolution ────────────────────────────────────────────────

  function sight(max) {
    var nodes = [];
    var elements = [];
    var field = [];
    var candidates = doc.querySelectorAll
      ? doc.querySelectorAll(
          'a[href], button, input:not([type="hidden"]), select, textarea, summary, label[for], ' +
          '[role="button"], [role="link"], [role="checkbox"], [role="radio"], [role="tab"], ' +
          '[role="menuitem"], [role="switch"], [role="option"], [role="combobox"], [role="searchbox"], ' +
          '[role="textbox"], [contenteditable=""], [contenteditable="true"], [onclick], ' +
          '[tabindex]:not([tabindex="-1"])'
        )
      : [];

    for (var i = 0; i < candidates.length; i++) {
      if (elements.length >= max && field.length >= MAX_MARKS) break;
      var el = candidates[i];
      if (!visible(el)) continue;
      if (field.length < MAX_MARKS && onScreen(el)) {
        field.push(el);
      }
      if (elements.length >= max) continue;

      var tag = String(el.tagName || '').toLowerCase();
      var role = (el.getAttribute && el.getAttribute('role')) ||
        (tag === 'input' ? 'input:' + String(el.type || 'text').toLowerCase() : tag);
      var secret = isSecretField(el);
      var label = labelOf(el);
      var val = valueOf(el);
      if (!label && !val && !secret) continue;

      var entry = {
        ref: '',
        role: role,
        label: label
      };
      var sel = selectorFor(el);
      if (sel) entry.selector = sel;
      if (el.disabled) entry.disabled = true;
      if (secret) {
        entry.value = null;
        entry.secret = true;
      } else if (val) {
        entry.value = val;
      }
      nodes.push(el);
      elements.push(entry);
    }
    return { nodes: nodes, elements: elements, field: field };
  }

  function survey(max, full) {
    var fresh = state.url !== here;
    if (fresh) {
      state.book = [];
      state.coined = {};
    }
    var book = state.book;
    var coined = state.coined;
    var seen = sight(max);
    var claimed = {};
    var kept = [];
    var added = [];
    var changed = [];
    var rebound = [];
    var waiting = [];
    var same = 0;

    function findKnown(el) {
      for (var k = 0; k < book.length; k++) {
        if (book[k].el === el) return book[k];
      }
      return null;
    }

    for (var i = 0; i < seen.elements.length; i++) {
      var entry = seen.elements[i];
      var bound = findKnown(seen.nodes[i]);
      if (!bound) {
        waiting.push(i);
        continue;
      }
      var moved = shifted(bound, entry);
      entry.ref = bound.ref;
      claimed[bound.ref] = true;
      kept.push(bound);
      if (!moved) {
        same++;
      } else {
        bound.label = entry.label;
        bound.name = entry.label || (entry.secret ? '' : (entry.value || ''));
        bound.off = !!entry.disabled;
        bound.secret = !!entry.secret;
        bound.value = entry.secret ? null : (entry.value || '');
        changed.push(moved);
      }
    }

    var pool = [];
    for (var p = 0; p < book.length; p++) {
      if (!claimed[book[p].ref] && !docContains(book[p].el)) {
        pool.push(book[p]);
      }
    }

    for (var w = 0; w < waiting.length; w++) {
      var idx = waiting[w];
      var wEntry = seen.elements[idx];
      var wEl = seen.nodes[idx];
      var now = {
        el: wEl,
        label: wEntry.label,
        name: wEntry.label || (wEntry.secret ? '' : (wEntry.value || '')),
        off: !!wEntry.disabled,
        secret: !!wEntry.secret,
        path: anchorOf(wEl),
        ref: '',
        role: wEntry.role,
        stable: stableOf(wEl),
        value: wEntry.secret ? null : (wEntry.value || '')
      };
      var best = null;
      var bestScore = 0;
      for (var c = 0; c < pool.length; c++) {
        if (claimed[pool[c].ref]) continue;
        var rung = affinity(pool[c], now);
        if (rung >= REBIND_BAR && rung > bestScore) {
          best = pool[c];
          bestScore = rung;
        }
      }
      if (best) {
        wEntry.ref = best.ref;
        best.el = wEl;
        best.label = now.label;
        best.name = now.name;
        best.off = now.off;
        best.secret = now.secret;
        best.path = now.path;
        best.stable = now.stable;
        best.value = now.value;
        claimed[best.ref] = true;
        kept.push(best);
        rebound.push(best.ref);
        continue;
      }
      now.ref = coin(coined, wEntry.role, now.name);
      wEntry.ref = now.ref;
      claimed[now.ref] = true;
      kept.push(now);
      added.push(wEntry);
    }

    var removed = [];
    for (var r = 0; r < book.length; r++) {
      if (claimed[book[r].ref]) continue;
      if (docContains(book[r].el) && visible(book[r].el)) {
        kept.push(book[r]);
        continue;
      }
      removed.push(book[r].ref);
    }

    state.book = kept;
    state.url = here;

    var churn = added.length + changed.length;
    if (fresh || full || churn * 2 >= seen.elements.length) {
      return { success: true, elements: seen.elements, field: seen.field };
    }
    var delta = { same: same };
    if (added.length) delta.added = added;
    if (changed.length) delta.changed = changed;
    if (removed.length) delta.removed = removed;
    if (rebound.length) delta.rebound = rebound;
    return { success: true, delta: delta, field: seen.field };
  }

  function resolve(refArg, selectorArg) {
    var ref = String(refArg || '').trim();
    if (ref) {
      if (state.url !== here) {
        return {
          error: 'The page navigated since the last snapshot, so ' + ref + ' is stale. Call elements again.'
        };
      }
      var bound = null;
      for (var i = 0; i < state.book.length; i++) {
        if (state.book[i].ref === ref) {
          bound = state.book[i];
          break;
        }
      }
      if (!bound) {
        return { error: 'Unknown element ' + ref + '. Call elements to get current refs.' };
      }
      if (!docContains(bound.el)) {
        return { error: ref + ' has been removed from the page since the last snapshot. Call elements again.' };
      }
      return { el: bound.el, ref: bound.ref };
    }
    var sel = String(selectorArg || '').trim();
    if (!sel) {
      return { error: 'Pass a ref from elements, or a CSS selector.' };
    }
    var el = null;
    try {
      el = doc.querySelector ? doc.querySelector(sel) : null;
    } catch (e) {
      return { error: 'Not a valid CSS selector: ' + sel };
    }
    return el ? { el: el, ref: '' } : { error: 'No element matches ' + sel + '.' };
  }

  function describe(el) {
    var label = labelOf(el);
    return String(el.tagName || '').toLowerCase() + (label ? ' "' + label + '"' : '');
  }

  function pointAt(el) {
    if (typeof el.getBoundingClientRect !== 'function') {
      return { clientX: 0, clientY: 0 };
    }
    var r = el.getBoundingClientRect();
    return {
      clientX: Math.round(r.left + r.width / 2),
      clientY: Math.round(r.top + r.height / 2)
    };
  }

  function answer(obj) {
    obj.url = doc.location ? String(doc.location.href || '') : here;
    obj.title = String(doc.title || '');
    return JSON.stringify(obj);
  }

  function fail(msg, code) {
    var out = { success: false, error: code || msg };
    if (code) out.message = msg;
    return answer(out);
  }

  // ── Act dispatch ──────────────────────────────────────────────────────────

  var verb = String(payload.action || '').trim().toLowerCase();

  if (verb === 'elements') {
    var maxArg = typeof payload.max === 'number' ? Math.floor(payload.max) : MAX_ELEMENTS;
    if (maxArg < 1) maxArg = 1;
    if (maxArg > MAX_ELEMENTS) maxArg = MAX_ELEMENTS;
    var looked = survey(maxArg, payload.full === true);
    var res = { success: true };
    if (looked.elements) res.elements = looked.elements;
    if (looked.delta) res.delta = looked.delta;
    if (!looked.delta && (!looked.elements || !looked.elements.length)) {
      res.note = 'No interactive elements found — the page may still be loading.';
    }
    return answer(res);
  }

  if (verb === 'hold') {
    var held = survey(MAX_ELEMENTS, false);
    for (var hi = 0; hi < state.book.length; hi++) {
      if (docContains(state.book[hi].el) && onScreen(state.book[hi].el)) {
        pinElement(state.book[hi].el, state.book[hi].ref);
      }
    }
    var holdRes = { success: true, acted: 'held the field' };
    if (held.elements) holdRes.elements = held.elements;
    if (held.delta) holdRes.delta = held.delta;
    return answer(holdRes);
  }

  if (verb === 'strobe') {
    var strobed = survey(MAX_ELEMENTS, false);
    var list = strobed.field || [];
    var cap = list.length > 20 ? 20 : list.length;
    for (var si = 0; si < cap; si++) {
      (function (el, delay) {
        if (win && typeof win.setTimeout === 'function') {
          win.setTimeout(function () { flashElement(el, '', 280); }, delay);
        } else {
          flashElement(el, '', 280);
        }
      })(list[si], si * 45);
    }
    var strobeRes = { success: true, acted: 'strobed the field' };
    if (strobed.elements) strobeRes.elements = strobed.elements;
    if (strobed.delta) strobeRes.delta = strobed.delta;
    return answer(strobeRes);
  }

  if (verb === 'unpin') {
    if (payload.ref || payload.selector) {
      var up = resolve(payload.ref, payload.selector);
      if (up.error) return fail(up.error);
      unpinElement(up.el);
      return answer({ success: true, acted: 'unpinned ' + describe(up.el) });
    }
    unpinElement(null);
    return answer({ success: true, acted: 'cleared every pin' });
  }

  if (verb === 'pin') {
    var pinned = resolve(payload.ref, payload.selector);
    if (pinned.error) return fail(pinned.error);
    if (pinned.el.scrollIntoView) {
      try { pinned.el.scrollIntoView({ behavior: 'instant', block: 'center', inline: 'nearest' }); } catch (e) {}
    }
    pinElement(pinned.el, payload.text || pinned.ref || labelOf(pinned.el));
    return answer({ success: true, acted: 'pinned ' + describe(pinned.el) });
  }

  if (verb === 'scroll') {
    var scroller = null;
    if (payload.ref || payload.selector) {
      var scTarget = resolve(payload.ref, payload.selector);
      if (scTarget.error) return fail(scTarget.error);
      scroller = scTarget.el;
    }
    var pageStep = Math.round(((win && win.innerHeight) ? win.innerHeight : 800) * 0.9);
    var deltaY = payload.to === 'top'
      ? -10000000
      : payload.to === 'bottom'
        ? 10000000
        : (typeof payload.amount === 'number' ? payload.amount : pageStep);
    if (scroller && typeof scroller.scrollBy === 'function') {
      scroller.scrollBy({ behavior: 'auto', top: deltaY });
    } else if (scroller) {
      scroller.scrollTop = (scroller.scrollTop || 0) + deltaY;
    } else if (win && typeof win.scrollBy === 'function') {
      win.scrollBy({ behavior: 'auto', top: deltaY });
    }
    return answer({
      success: true,
      acted: scroller ? 'scrolled ' + describe(scroller) : 'scrolled the page'
    });
  }

  var resolved = resolve(payload.ref, payload.selector);
  if (resolved.error || !resolved.el) {
    return fail(resolved.error || 'No target.');
  }
  var el = resolved.el;

  if (el.scrollIntoView) {
    try { el.scrollIntoView({ behavior: 'instant', block: 'center', inline: 'nearest' }); } catch (e) {}
  }

  if (verb === 'hover') {
    var ptH = pointAt(el);
    var hInit = { bubbles: true, cancelable: true, clientX: ptH.clientX, clientY: ptH.clientY };
    flashElement(el, resolved.ref || labelOf(el), 900);
    if (typeof win.PointerEvent === 'function') {
      el.dispatchEvent(new win.PointerEvent('pointerover', hInit));
      el.dispatchEvent(new win.PointerEvent('pointermove', hInit));
    }
    if (typeof win.MouseEvent === 'function') {
      el.dispatchEvent(new win.MouseEvent('mouseover', hInit));
      el.dispatchEvent(new win.MouseEvent('mousemove', hInit));
    }
    return answer({ success: true, acted: 'hovered over ' + describe(el) });
  }

  if (el.disabled) {
    return fail(describe(el) + ' is disabled.');
  }

  if (verb === 'click') {
    var ptC = pointAt(el);
    var cInit = { bubbles: true, cancelable: true, clientX: ptC.clientX, clientY: ptC.clientY };
    flashElement(el, resolved.ref || labelOf(el), 900);
    if (typeof win.PointerEvent === 'function') {
      el.dispatchEvent(new win.PointerEvent('pointerdown', cInit));
      el.dispatchEvent(new win.PointerEvent('pointerup', cInit));
    }
    if (typeof win.MouseEvent === 'function') {
      el.dispatchEvent(new win.MouseEvent('mousedown', cInit));
      el.dispatchEvent(new win.MouseEvent('mouseup', cInit));
    }
    if (typeof el.click === 'function') {
      el.click();
    }
    return answer({ success: true, acted: 'clicked ' + describe(el) });
  }

  if (verb === 'type') {
    if (isSecretField(el)) {
      return fail(
        'Refused to type into a password, one-time code, or payment card field. Ask the user to take over the page and enter it themselves.',
        'secret_field'
      );
    }
    var text = payload.text === null || payload.text === undefined ? '' : String(payload.text);
    var tagName = String(el.tagName || '').toUpperCase();
    var ceAttr = el.getAttribute ? el.getAttribute('contenteditable') : null;
    var isEditable = el.isContentEditable === true || (ceAttr !== null && ceAttr !== 'false');

    flashElement(el, resolved.ref || labelOf(el), 900);
    if (typeof el.focus === 'function') el.focus();

    if (isEditable) {
      var inserted = false;
      try {
        if (typeof doc.execCommand === 'function') {
          inserted = doc.execCommand('insertText', false, text);
        }
      } catch (e) {}
      if (!inserted) {
        el.textContent = text;
      }
    } else if (tagName === 'INPUT' || tagName === 'TEXTAREA') {
      var proto = tagName === 'TEXTAREA'
        ? (win.HTMLTextAreaElement && win.HTMLTextAreaElement.prototype)
        : (win.HTMLInputElement && win.HTMLInputElement.prototype);
      var desc = proto && Object.getOwnPropertyDescriptor ? Object.getOwnPropertyDescriptor(proto, 'value') : null;
      if (desc && typeof desc.set === 'function') {
        desc.set.call(el, text);
      } else {
        el.value = text;
      }
    } else if (tagName === 'SELECT') {
      return fail(describe(el) + ' is a dropdown — click it and click the option you want.');
    } else {
      return fail(describe(el) + ' is not a text field.');
    }

    if (typeof win.InputEvent === 'function') {
      el.dispatchEvent(new win.InputEvent('input', { data: text, inputType: 'insertText', bubbles: true }));
    } else if (typeof win.Event === 'function') {
      el.dispatchEvent(new win.Event('input', { bubbles: true }));
    }
    if (typeof win.Event === 'function') {
      el.dispatchEvent(new win.Event('change', { bubbles: true }));
    }

    if (payload.submit === true) {
      var enterInit = {
        bubbles: true,
        cancelable: true,
        code: 'Enter',
        key: 'Enter',
        keyCode: 13,
        which: 13
      };
      if (typeof win.KeyboardEvent === 'function') {
        el.dispatchEvent(new win.KeyboardEvent('keydown', enterInit));
        el.dispatchEvent(new win.KeyboardEvent('keyup', enterInit));
      }
      if (el.form) {
        if (typeof el.form.requestSubmit === 'function') {
          el.form.requestSubmit();
        } else if (typeof el.form.submit === 'function') {
          el.form.submit();
        }
      }
    }

    return answer({
      success: true,
      acted: 'typed into ' + describe(el) + (payload.submit === true ? ' and submitted' : '')
    });
  }

  if (verb === 'press') {
    var key = String(payload.key || '');
    if (!key) {
      return fail('Pass the key to press, e.g. "Enter" or "Escape".');
    }
    var pTag = String(el.tagName || '').toUpperCase();
    var isRoot = !pTag || pTag === 'BODY' || pTag === 'HTML';
    if (key.length === 1 && isRoot && payload.allow_shortcut !== true) {
      return fail(
        'Refused to press a printable key on ' + (pTag || 'body') + '. That would be a page shortcut; pass allow_shortcut to opt in.',
        'shortcut_refused'
      );
    }
    flashElement(el, resolved.ref || labelOf(el), 900);
    if (typeof el.focus === 'function') el.focus();
    var keyCodeMap = { Enter: 13, Escape: 27, Tab: 9, Backspace: 8, ArrowUp: 38, ArrowDown: 40, ArrowLeft: 37, ArrowRight: 39 };
    var kCode = keyCodeMap[key] || (key.length === 1 ? key.toUpperCase().charCodeAt(0) : 0);
    var kInit = {
      bubbles: true,
      cancelable: true,
      code: key.length === 1 ? 'Key' + key.toUpperCase() : key,
      key: key,
      keyCode: kCode,
      which: kCode
    };
    if (typeof win.KeyboardEvent === 'function') {
      el.dispatchEvent(new win.KeyboardEvent('keydown', kInit));
      el.dispatchEvent(new win.KeyboardEvent('keyup', kInit));
    }
    return answer({ success: true, acted: 'pressed ' + key + ' on ' + describe(el) });
  }

  return fail('Unknown action: ' + verb);
})''';
}
