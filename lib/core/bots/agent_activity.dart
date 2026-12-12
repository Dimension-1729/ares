// What each agent is doing right now, and the halo its avatar wears for it:
// green while it works, yellow while it waits on you, red when its last turn
// failed. The avatar moves while it works or waits; with reduce motion on it
// keeps the coloured ring and glow but holds still.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../nextgen/nextgen_l10n.dart';
import '../../nextgen/theme/nextgen_theme.dart';

enum AgentActivity { idle, working, waiting, error }

/// Live activity per agent (profile name).
///
/// Two sources feed it:
/// * Hermes's `session.active_list`: every live session in the gateway
///   process with its status (`working`, `waiting` on an approval or
///   question, `starting`, `idle`), keyed by stored session id.
/// * What Ares sees itself: an agent's chat open here (running, waiting on
///   you, last turn failed) and Agent Bubbles replies. Hermes keeps no
///   "last turn failed" record, so red comes only from failures seen here.
class AgentActivityBoard extends ChangeNotifier {
  AgentActivityBoard();

  static final AgentActivityBoard instance = AgentActivityBoard();

  /// Stored session id → live status from the gateway.
  Map<String, AgentActivity> _live = const {};

  /// Agent → activity of its chat open in Ares.
  final Map<String, AgentActivity> _chats = {};
  final Map<String, Map<Object, AgentActivity>> _sources = {};

  /// One scoped UI observer/turn. The source is local bookkeeping, not a
  /// fabricated remote session id. Concurrent turns for one profile aggregate.
  void reportSource(
    String agent, {
    required Object source,
    required bool running,
    required bool waiting,
    required bool failed,
  }) {
    final key = _key(agent);
    final reports = _sources.putIfAbsent(key, () => {});
    final next = waiting
        ? AgentActivity.waiting
        : running
        ? AgentActivity.working
        : failed
        ? AgentActivity.error
        : AgentActivity.idle;
    var changed = reports[source] != next;
    reports[source] = next;
    if (running || waiting) {
      changed |= _failed.remove(key);
    } else if (failed) {
      changed |= _failed.add(key);
    }
    if (changed) notifyListeners();
  }

  void closeSource(String agent, {required Object source}) {
    final key = _key(agent);
    final reports = _sources[key];
    if (reports == null || reports.remove(source) == null) return;
    if (reports.isEmpty) _sources.remove(key);
    notifyListeners();
  }

  /// Agents whose last turn seen in Ares failed.
  final Set<String> _failed = {};

  static String _key(String agent) => agent.trim().toLowerCase();

  /// Replaces the gateway's live sessions (from `session.active_list`).
  void setLiveSessions(Map<String, AgentActivity> byStoredId) {
    if (mapEquals(byStoredId, _live)) return;
    _live = Map.unmodifiable(byStoredId);
    notifyListeners();
  }

  /// Parses a `session.active_list` result.
  static Map<String, AgentActivity> parseActiveList(Object? result) {
    final out = <String, AgentActivity>{};
    final rows = result is Map ? result['sessions'] : null;
    if (rows is! List) return out;
    for (final row in rows) {
      if (row is! Map) continue;
      final status = switch (row['status']) {
        'working' || 'starting' => AgentActivity.working,
        'waiting' => AgentActivity.waiting,
        _ => null,
      };
      if (status == null) continue;
      for (final id in [row['session_key'], row['id']]) {
        if (id is String && id.isNotEmpty) out[id] = status;
      }
    }
    return out;
  }

  /// The state of [agent]'s chat open in Ares.
  void reportChat(
    String agent, {
    required bool running,
    required bool waiting,
    required bool failed,
  }) {
    final key = _key(agent);
    final next = waiting
        ? AgentActivity.waiting
        : running
        ? AgentActivity.working
        : AgentActivity.idle;
    var changed = _chats[key] != next;
    _chats[key] = next;
    if (running || waiting) {
      changed |= _failed.remove(key);
    } else if (failed) {
      changed |= _failed.add(key);
    } else {
      changed |= _failed.remove(key);
    }
    if (changed) notifyListeners();
  }

  /// The chat closed: its live state goes, a failure stays until the next
  /// turn.
  void chatClosed(String agent) {
    if (_chats.remove(_key(agent)) != null) notifyListeners();
  }

  /// A turn for [agent] outside its chat (Agent Bubbles) finished.
  void reportTurn(String agent, {required bool failed}) {
    final key = _key(agent);
    final changed = failed ? _failed.add(key) : _failed.remove(key);
    if (changed) notifyListeners();
  }

  /// [agent]'s activity, given the stored sessions it owns.
  AgentActivity of(String agent, Iterable<String?> sessionIds) {
    final key = _key(agent);
    var working = _chats[key] == AgentActivity.working;
    var waiting = _chats[key] == AgentActivity.waiting;
    for (final activity in _sources[key]?.values ?? const <AgentActivity>[]) {
      working |= activity == AgentActivity.working;
      waiting |= activity == AgentActivity.waiting;
    }
    for (final id in sessionIds) {
      if (id == null) continue;
      switch (_live[id]) {
        case AgentActivity.waiting:
          waiting = true;
        case AgentActivity.working:
          working = true;
        default:
      }
    }
    if (waiting) return AgentActivity.waiting;
    if (working) return AgentActivity.working;
    if (_failed.contains(key)) return AgentActivity.error;
    return AgentActivity.idle;
  }

  @visibleForTesting
  void reset() {
    _live = const {};
    _chats.clear();
    _sources.clear();
    _failed.clear();
    notifyListeners();
  }
}

/// The halo and motion an avatar wears for [activity]. Draws nothing extra
/// while idle.
class AgentActivityHalo extends StatefulWidget {
  const AgentActivityHalo({
    super.key,
    required this.activity,
    required this.size,
    required this.child,
    this.activityColor,
  });

  final Color? activityColor;
  final AgentActivity activity;
  final double size;
  final Widget child;

  @override
  State<AgentActivityHalo> createState() => _AgentActivityHaloState();
}

class _AgentActivityHaloState extends State<AgentActivityHalo>
    with TickerProviderStateMixin {
  AnimationController? _beat;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  bool get _moving => widget.activity != AgentActivity.idle && !_still;

  void _sync() {
    if (_moving) {
      _beat ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      )..repeat();
    } else {
      _beat?.dispose();
      _beat = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AgentActivityHalo old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _beat?.dispose();
    super.dispose();
  }

  String? _label() => switch (widget.activity) {
    AgentActivity.idle => null,
    AgentActivity.working => ngL.ng_agent_status_working,
    AgentActivity.waiting => ngL.ng_agent_status_waiting,
    AgentActivity.error => ngL.ng_agent_status_error,
  };

  Widget _frame(double t) {
    final c = NgColors.of(context);
    final size = widget.size;
    final color =
        widget.activityColor ??
        switch (widget.activity) {
          AgentActivity.working => c.success,
          AgentActivity.waiting => c.warning,
          AgentActivity.error => c.danger,
          AgentActivity.idle => Colors.transparent,
        };
    // 0 → 1 → 0 once per beat; held at its middle when still.
    final pulse = _beat == null ? .6 : .5 - .5 * math.cos(2 * math.pi * t);
    final (glowAlpha, blur) = switch (widget.activity) {
      AgentActivity.working => (.35 + .4 * pulse, .16 + .16 * pulse),
      AgentActivity.waiting => (.3 + .5 * pulse, .14 + .18 * pulse),
      AgentActivity.error => (.5 + .2 * pulse, .18 + .06 * pulse),
      AgentActivity.idle => (0.0, 0.0),
    };
    Widget out = DecoratedBox(
      key: ValueKey('agent-halo-${widget.activity.name}'),
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: .9),
          width: math.max(1.5, size * .05),
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            if (c.glow)
              BoxShadow(
                color: color.withValues(alpha: glowAlpha),
                blurRadius: size * blur,
                spreadRadius: size * .04,
              ),
          ],
        ),
        child: widget.child,
      ),
    );
    if (_beat != null) {
      switch (widget.activity) {
        case AgentActivity.working:
          // A light bob, twice a beat, and a breath of scale.
          out = Transform.translate(
            offset: Offset(0, -size * .035 * math.sin(4 * math.pi * t).abs()),
            child: Transform.scale(scale: 1 + .03 * pulse, child: out),
          );
        case AgentActivity.waiting:
          // A small wiggle at the start of each beat: "over here".
          final wiggle = t < .3 ? math.sin(t / .3 * 3 * math.pi) * .09 : 0.0;
          out = Transform.rotate(angle: wiggle, child: out);
        case AgentActivity.error:
        case AgentActivity.idle:
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity == AgentActivity.idle) return widget.child;
    final beat = _beat;
    final label = _label();
    return Semantics(
      value: label,
      child: Tooltip(
        message: label ?? '',
        child: beat == null
            ? _frame(0)
            : AnimatedBuilder(
                animation: beat,
                builder: (_, _) => _frame(beat.value),
              ),
      ),
    );
  }
}

/// The status in words, in its colour, for a bar beside the agent's name.
/// Nothing while idle.
class AgentActivityLabel extends StatelessWidget {
  const AgentActivityLabel({super.key, required this.activity});

  final AgentActivity activity;

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final (text, color) = switch (activity) {
      AgentActivity.idle => (null, c.text3),
      AgentActivity.working => (ngL.ng_agent_status_working, c.success),
      AgentActivity.waiting => (ngL.ng_agent_status_waiting, c.warning),
      AgentActivity.error => (ngL.ng_agent_status_error, c.danger),
    };
    if (text == null) return const SizedBox.shrink();
    return Padding(
      key: ValueKey('agent-status-${activity.name}'),
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: NgType.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
