import 'dart:convert';

/// Pure Dart helpers for the Agent Browser protocol, mirroring the injected
/// page script's ref naming, delta computation, secret-field classification,
/// text paging and platform JS result decoding.
///
/// Ref naming and re-bind affinity match Hermes Agent's preview act engine
/// (`apps/desktop/src/lib/preview-act/`, MIT licence; see `NOTICE.md`).
abstract final class AgentBrowserRules {
  /// Hard cap on page text returned by a single `preview.read` call.
  static const int maxReadChars = 24000;

  /// Hard cap on interactive elements returned by `action="elements"`.
  static const int maxElements = 120;

  /// Minimum affinity score (0..1) required to rebind a handle to a rebuilt
  /// DOM node after a framework re-render.
  static const double rebindThreshold = 0.6;

  static const Set<String> _secretAutocompleteTokens = {
    'current-password',
    'new-password',
    'one-time-code',
    'cc-number',
    'cc-csc',
  };

  /// True when a form field carries credentials, OTPs, or payment card data
  /// that the agent must never read or type into.
  static bool isSecretField({String? type, String? autocomplete}) {
    final normalizedType = (type ?? '').trim().toLowerCase();
    if (normalizedType == 'password') return true;
    final rawAuto = (autocomplete ?? '').trim().toLowerCase();
    if (rawAuto.isEmpty) return false;
    for (final token in rawAuto.split(RegExp(r'\s+'))) {
      if (token.isEmpty) continue;
      if (_secretAutocompleteTokens.contains(token) ||
          token.startsWith('cc-exp')) {
        return true;
      }
    }
    return false;
  }

  /// Handle stem by role (`btn`, `lnk`, `srch`, `chk`, `rdo`, `sel`, `txt`,
  /// `sw`, `tab`, `mi`, `opt`, `inp`, `el`).
  static String stemOf(String role) {
    if (role == 'button' || role == 'summary') return 'btn';
    if (role == 'a' || role == 'link') return 'lnk';
    if (role == 'input:search' || role == 'searchbox') return 'srch';
    if (role == 'input:checkbox' || role == 'checkbox') return 'chk';
    if (role == 'input:radio' || role == 'radio') return 'rdo';
    if (role == 'select' || role == 'combobox') return 'sel';
    if (role == 'textarea') return 'txt';
    if (role == 'switch') return 'sw';
    if (role == 'tab') return 'tab';
    if (role == 'menuitem') return 'mi';
    if (role == 'option') return 'opt';
    return role.startsWith('input') || role == 'textbox' ? 'inp' : 'el';
  }

  /// Lowercase, hyphenated slug up to 24 characters.
  static String slugifyLabel(String name) {
    final buf = StringBuffer();
    var dash = false;
    for (var i = 0; i < name.length && buf.length < 24; i++) {
      final ch = name[i];
      if (RegExp(r'[a-zA-Z0-9]').hasMatch(ch)) {
        buf.write(ch.toLowerCase());
        dash = false;
      } else if (!dash && buf.isNotEmpty) {
        buf.write('-');
        dash = true;
      }
    }
    return buf.toString().replaceFirst(RegExp(r'-+$'), '');
  }

  /// Mints a legible, deduplicated ref handle (e.g. `btn-sign-in`,
  /// `btn-sign-in-1`) without ever rewinding retired suffixes on the same page.
  static String coinRef(Map<String, int> coined, String role, String name) {
    final named = slugifyLabel(name);
    final stem = named.isEmpty ? stemOf(role) : '${stemOf(role)}-$named';
    final nth = coined[stem] ?? 0;
    coined[stem] = nth + 1;
    return nth == 0 ? stem : '$stem-$nth';
  }

  /// True when two labels share at least half their words (e.g. `"Inbox"` vs
  /// `"Inbox (3)"`).
  static bool labelsAlike(String a, String b) {
    if (a.isEmpty || b.isEmpty) return false;
    final one = a
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final two = b
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final both = one.where(two.contains).length;
    final union = one.length + two.where((w) => !one.contains(w)).length;
    return union > 0 && both / union >= 0.5;
  }

  /// Similarity score (0..1) between a remembered element and a fresh one.
  static double computeAffinity(
    AgentBrowserElementRecord was,
    AgentBrowserElementRecord now,
  ) {
    if (was.role != now.role) return 0;
    if (was.stable.isNotEmpty && now.stable.isNotEmpty) {
      return was.stable == now.stable ? 1.0 : 0.0;
    }
    var score = 0.0;
    if (was.name.isNotEmpty && was.name == now.name) {
      score += 0.6;
    } else if (labelsAlike(was.name, now.name)) {
      score += 0.4;
    }
    if (was.path.isNotEmpty && was.path == now.path) {
      score += 0.3;
    }
    return score;
  }

  /// Field-by-field diff for an element that kept its ref, or null if unchanged.
  static Map<String, Object?>? computeElementChange(
    AgentBrowserElementRecord was,
    AgentBrowserElementRecord now,
  ) {
    if (was.label == now.label &&
        was.value == now.value &&
        was.disabled == now.disabled &&
        was.secret == now.secret) {
      return null;
    }
    final moved = <String, Object?>{'ref': was.ref};
    if (was.label != now.label) moved['label'] = now.label;
    if (was.secret != now.secret) {
      moved['secret'] = now.secret;
      moved['value'] = now.secret ? null : (now.value ?? '');
    } else if (was.value != now.value) {
      moved['value'] = now.secret ? null : (now.value ?? '');
    }
    if (was.disabled != now.disabled) moved['disabled'] = now.disabled;
    return moved;
  }

  /// Computes a full inventory or compact delta from [previous] to [current].
  ///
  /// Elements sharing [AgentBrowserElementRecord.nodeKey] keep their ref;
  /// replaced nodes are rebound when [computeAffinity] meets [rebindThreshold].
  static AgentBrowserDeltaOutcome computeInventoryDelta({
    required List<AgentBrowserElementRecord> previous,
    required List<AgentBrowserElementRecord> current,
    required Map<String, int> coined,
    required bool fresh,
    bool full = false,
  }) {
    final claimed = <String>{};
    final kept = <AgentBrowserElementRecord>[];
    final added = <Map<String, Object?>>[];
    final changed = <Map<String, Object?>>[];
    final rebound = <String>[];
    final byNode = <Object, AgentBrowserElementRecord>{
      for (final b in previous) b.nodeKey: b,
    };
    final waiting = <int>[];
    final assignedRefs = List<String>.filled(current.length, '');
    var same = 0;

    // Pass 1: exact node identity.
    for (var i = 0; i < current.length; i++) {
      final cur = current[i];
      final prev = byNode[cur.nodeKey];
      if (prev == null) {
        waiting.add(i);
        continue;
      }
      final nextRec = cur.withRef(prev.ref);
      assignedRefs[i] = prev.ref;
      claimed.add(prev.ref);
      kept.add(nextRec);
      final moved = computeElementChange(prev, nextRec);
      if (moved == null) {
        same++;
      } else {
        changed.add(moved);
      }
    }

    // Pass 2: re-bind replaced nodes or coin new refs.
    final pool = [
      for (final b in previous)
        if (!claimed.contains(b.ref)) b,
    ];
    for (final i in waiting) {
      final cur = current[i];
      AgentBrowserElementRecord? best;
      var bestScore = 0.0;
      for (final cand in pool) {
        if (claimed.contains(cand.ref)) continue;
        final score = computeAffinity(cand, cur);
        if (score >= rebindThreshold && score > bestScore) {
          best = cand;
          bestScore = score;
        }
      }
      if (best != null) {
        final nextRec = cur.withRef(best.ref);
        assignedRefs[i] = best.ref;
        claimed.add(best.ref);
        kept.add(nextRec);
        rebound.add(best.ref);
        continue;
      }
      final ref = coinRef(coined, cur.role, cur.name);
      final nextRec = cur.withRef(ref);
      assignedRefs[i] = ref;
      claimed.add(ref);
      kept.add(nextRec);
      added.add(nextRec.toJson());
    }

    final removed = <String>[
      for (final b in previous)
        if (!claimed.contains(b.ref)) b.ref,
    ];

    final allJson = [
      for (var i = 0; i < current.length; i++)
        current[i].withRef(assignedRefs[i]).toJson(),
    ];

    final churn = added.length + changed.length;
    if (fresh || full || churn * 2 >= current.length) {
      return AgentBrowserDeltaOutcome(
        book: kept,
        payload: {'success': true, 'elements': allJson},
      );
    }

    final delta = <String, Object?>{'same': same};
    if (added.isNotEmpty) delta['added'] = added;
    if (changed.isNotEmpty) delta['changed'] = changed;
    if (removed.isNotEmpty) delta['removed'] = removed;
    if (rebound.isNotEmpty) delta['rebound'] = rebound;
    return AgentBrowserDeltaOutcome(
      book: kept,
      payload: {'success': true, 'delta': delta},
    );
  }

  /// Windows visible page text to `[start, end)` with a hard cap of
  /// [maxReadChars].
  static Map<String, Object?> windowPageText({
    required String url,
    required String title,
    required String text,
    int? start,
    int? count,
    String? note,
  }) {
    final total = text.length;
    final from = (start ?? 0).clamp(0, total);
    final want = (count ?? maxReadChars).clamp(1, maxReadChars);
    final to = (from + want).clamp(from, total);
    return {
      'kind': 'url',
      'url': url,
      'title': title,
      'text': text.substring(from, to),
      'start': from,
      'end': to,
      'total_chars': total,
      if (note != null && note.isNotEmpty) 'note': note,
    };
  }

  /// True when a `preview.act` verb mutates page state, navigation, or chrome
  /// (i.e. anything other than read-only `elements` or `preview.read`).
  static bool isStateChangingAction(String method, String? action) {
    if (method == 'preview.read') return false;
    final verb = (action ?? '').trim().toLowerCase();
    return verb != 'elements';
  }

  /// Decodes the platform-dependent value returned by
  /// `runJavaScriptReturningResult` / `executeScript` into a JSON map.
  ///
  /// Android `webview_flutter` often wraps returned JS strings in an extra
  /// layer of JSON quoting (e.g. `"\"{\\\"success\\\":true}\""`), whereas
  /// iOS/macOS return the raw string (`"{\"success\":true}"`) and Windows
  /// `webview_windows` already calls `jsonDecode` once.
  static Map<String, dynamic>? decodeJsJsonResult(Object? raw) {
    if (raw == null) return null;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == 'null' || trimmed == 'undefined') {
      return null;
    }
    Object? current = trimmed;
    for (var depth = 0; depth < 3; depth++) {
      if (current is Map<String, dynamic>) return current;
      if (current is Map) return Map<String, dynamic>.from(current);
      if (current is! String) return null;
      try {
        current = jsonDecode(current);
      } catch (_) {
        return null;
      }
    }
    if (current is Map<String, dynamic>) return current;
    if (current is Map) return Map<String, dynamic>.from(current);
    return null;
  }
}

/// One element entry used by [AgentBrowserRules.computeInventoryDelta].
class AgentBrowserElementRecord {
  const AgentBrowserElementRecord({
    required this.nodeKey,
    required this.role,
    required this.label,
    this.ref = '',
    this.value,
    this.secret = false,
    this.disabled = false,
    this.selector,
    this.stable = '',
    this.path = 'root',
  });

  final Object nodeKey;
  final String role;
  final String label;
  final String ref;
  final String? value;
  final bool secret;
  final bool disabled;
  final String? selector;
  final String stable;
  final String path;

  String get name => label.isNotEmpty ? label : (secret ? '' : (value ?? ''));

  AgentBrowserElementRecord withRef(String nextRef) =>
      AgentBrowserElementRecord(
        nodeKey: nodeKey,
        role: role,
        label: label,
        ref: nextRef,
        value: value,
        secret: secret,
        disabled: disabled,
        selector: selector,
        stable: stable,
        path: path,
      );

  Map<String, Object?> toJson() => {
    'ref': ref,
    'role': role,
    'label': label,
    if (selector != null && selector!.isNotEmpty) 'selector': selector,
    if (disabled) 'disabled': true,
    if (secret) ...{
      'value': null,
      'secret': true,
    } else if (value != null && value!.isNotEmpty)
      'value': value,
  };
}

class AgentBrowserDeltaOutcome {
  const AgentBrowserDeltaOutcome({required this.book, required this.payload});

  final List<AgentBrowserElementRecord> book;
  final Map<String, Object?> payload;
}
