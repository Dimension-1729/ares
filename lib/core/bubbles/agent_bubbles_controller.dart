import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../nextgen/data/nextgen_gateway.dart';
import '../../nextgen/nextgen_preferences.dart';
import '../../nextgen/nextgen_l10n.dart';
import '../../nextgen/data/agent_activity_feed.dart';
import '../services/connection_mutation_barrier.dart';
import '../bots/pantheon.dart';
import '../bots/pantheon_picker.dart' show renderPantheonPng;
import '../desktop/desktop_os.dart';
import '../services/remote_workspace.dart' show BotRosterProfile;
import 'agent_bubbles_platform.dart';
import 'agent_bubbles_prefs.dart';
import 'agent_bubbles_protocol.dart';

/// Coordinates Agent Bubbles in the primary Ares process:
/// - Tracks pinned agents and their Pantheon avatars + latest chat snippets
/// - Shows floating bubbles when Ares is minimised and hides them on restore
/// - Relays messages sent from a bubble popup through the active gateway
///   without ever exposing credentials to the bubble window.
class AgentBubblesController {
  AgentBubblesController({
    AgentBubblesPrefs? prefs,
    AgentBubblesPlatform? platform,
  }) : _prefs = prefs ?? AgentBubblesPrefs.instance,
       _platform = platform ?? AgentBubblesPlatform.instance {
    _prefs.addListener(_onPrefsChanged);
    _platform.onSend = _handleSend;
    _platform.onSelect = _handleSelect;
    _platform.onOpenMain = _handleOpenMain;
    _platform.onDismissed = _handleDismissed;
  }

  static final AgentBubblesController instance = AgentBubblesController();

  final AgentBubblesPrefs _prefs;
  final AgentBubblesPlatform _platform;

  NextGenGateway? _gateway;
  bool _minimised = false;
  bool _dismissedWhileMinimised = false;
  final Map<String, BubbleAgent> _agents = {};
  final Map<String, String> _agentSessions = {};

  /// Optional callback invoked when the user clicks "Open in Ares" from a
  /// bubble popup (e.g. brings the main window forward and opens that chat).
  void Function(String agentName)? onRequestOpenAgent;

  bool get isMinimised => _minimised;

  void attachGateway(NextGenGateway? gateway) {
    if (identical(_gateway, gateway)) return;
    _gateway = gateway;
    _agents.clear();
    _agentSessions.clear();
  }

  /// Registers or updates roster metadata for agents (called by `BotsScreen`
  /// when the agent roster loads or updates).
  void updateRoster(
    List<BotRosterProfile> roster, {
    required PantheonLook Function(BotRosterProfile bot) pantheonOf,
  }) {
    for (final bot in roster) {
      final key = bot.name.trim().toLowerCase();
      final look = pantheonOf(bot);
      final existing = _agents[key];
      _agents[key] = BubbleAgent(
        name: bot.name,
        title: bot.title.isNotEmpty ? bot.title : bot.name,
        god: look.god,
        tone: look.tone,
        busy: existing?.busy ?? false,
        unread: existing?.unread ?? 0,
        messages: existing?.messages ?? const [],
        error: existing?.error,
        iconPngBase64: existing?.iconPngBase64,
      );
    }
    if (_minimised && _prefs.enabled && !_dismissedWhileMinimised) {
      unawaited(_syncBubbles());
    }
  }

  /// Called when the primary Ares window is minimised/backgrounded or restored.
  Future<void> setMinimised(bool minimised) async {
    if (!supportsAgentBubbles) return;
    if (_minimised == minimised) return;
    _minimised = minimised;
    if (!minimised) {
      _dismissedWhileMinimised = false;
      await _platform.dismissBubbles();
      return;
    }
    if (_prefs.enabled && _prefs.pinnedAgents.isNotEmpty) {
      await _syncBubbles();
    }
  }

  void _onPrefsChanged() {
    if (!_prefs.enabled || _prefs.pinnedAgents.isEmpty) {
      unawaited(_platform.dismissBubbles());
      return;
    }
    if (_minimised && !_dismissedWhileMinimised) {
      unawaited(_syncBubbles());
    }
  }

  void _handleDismissed() {
    _dismissedWhileMinimised = true;
  }

  Future<List<BubbleAgent>> _pinnedSnapshots({
    bool includeIcons = false,
  }) async {
    final pinned = _prefs.pinnedAgents;
    final out = <BubbleAgent>[];
    for (final norm in pinned) {
      final base =
          _agents[norm] ??
          BubbleAgent(
            name: norm,
            title: norm == 'default' ? 'Hermes' : norm,
            god: defaultPantheonGod(norm).id,
            tone: 'theme',
          );
      if (includeIcons && base.iconPngBase64 == null) {
        try {
          final png = await renderPantheonPng(
            PantheonLook(god: base.god, tone: base.tone),
            brightness: Brightness.dark,
            accent: NextGenLook.instance.accent,
          );
          final updated = base.copyWith(iconPngBase64: base64Encode(png.bytes));
          _agents[norm] = updated;
          out.add(updated);
          continue;
        } catch (_) {
          // Fall back to icon-less snapshot if rendering is unavailable.
        }
      }
      out.add(base);
    }
    return out;
  }

  @visibleForTesting
  Future<void> syncNow() => _syncBubbles();

  Future<void> _syncBubbles() async {
    if (!supportsAgentBubbles || !_prefs.enabled) return;
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final snapshots = await _pinnedSnapshots(includeIcons: isAndroid);
    if (snapshots.isEmpty) {
      await _platform.dismissBubbles();
      return;
    }
    final look = NextGenLook.instance;
    final appearance = BubbleAppearance(
      themeMode: look.themeMode.name,
      accent: look.accent.name,
      pureBlack: look.pureBlack,
    );
    await _platform.showBubbles(snapshots, appearance: appearance);
  }

  Future<void> _handleSelect(String agentName) async {
    final norm = agentName.trim().toLowerCase();
    final current = _agents[norm];
    if (current == null) return;
    await _platform.updateAgent(current);
  }

  Future<void> _handleOpenMain(String agentName) async {
    if (isDesktopOs) {
      await const DesktopShell().showWindow();
    }
    onRequestOpenAgent?.call(agentName);
  }

  Future<void> _handleSend(String agentName, String text) async {
    final admittedGateway = _gateway;
    final admittedAccount = admittedGateway == null
        ? null
        : ConnectionMutationBarrier.capture(admittedGateway.connection.id);
    final norm = agentName.trim().toLowerCase();
    final existing =
        _agents[norm] ??
        BubbleAgent(
          name: agentName,
          title: agentName == 'default' ? 'Hermes' : agentName,
          god: defaultPantheonGod(agentName).id,
          tone: 'theme',
        );
    final userMsg = BubbleMessage(
      role: 'user',
      text: text,
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
    var working = existing.copyWith(
      busy: true,
      error: null,
      messages: [...existing.messages, userMsg],
    );
    _agents[norm] = working;
    await _platform.updateAgent(working);

    final gateway = admittedGateway;
    if (!identical(gateway, _gateway) ||
        (gateway != null &&
            !ConnectionMutationBarrier.isCurrent(
              gateway.connection.id,
              admittedAccount,
            ))) {
      return;
    }
    if (gateway == null) {
      working = working.copyWith(
        busy: false,
        error: ngL.ng_bubbles_not_connected,
      );
      _agents[norm] = working;
      await _platform.updateAgent(working);
      return;
    }

    final activityBoard = NgAgentActivityFeed.boardForConnection(
      gateway.connection,
    );
    final account = ConnectionMutationBarrier.capture(gateway.connection.id);
    bool current() =>
        identical(gateway, _gateway) &&
        ConnectionMutationBarrier.isCurrent(gateway.connection.id, account);
    final activitySource = Object();
    activityBoard.reportSource(
      existing.name,
      source: activitySource,
      running: true,
      waiting: false,
      failed: false,
    );
    try {
      final replyText = await _sendViaGateway(gateway, existing.name, text);
      if (!current()) return;
      final updated = working.copyWith(
        busy: false,
        error: null,
        messages: [
          ...working.messages,
          BubbleMessage(
            role: 'assistant',
            text: replyText,
            timestampMs: DateTime.now().millisecondsSinceEpoch,
          ),
        ],
      );
      _agents[norm] = updated;
      activityBoard.reportSource(
        existing.name,
        source: activitySource,
        running: false,
        waiting: false,
        failed: false,
      );
      await _platform.updateAgent(updated);
    } catch (e) {
      if (!current()) return;
      activityBoard.reportSource(
        existing.name,
        source: activitySource,
        running: false,
        waiting: false,
        failed: true,
      );
      final failed = working.copyWith(
        busy: false,
        error: 'Could not reach ${existing.title}: $e',
      );
      _agents[norm] = failed;
      await _platform.updateAgent(failed);
    } finally {
      activityBoard.closeSource(existing.name, source: activitySource);
    }
  }

  Future<String> _sendViaGateway(
    NextGenGateway gateway,
    String agentName,
    String prompt,
  ) async {
    final norm = agentName.trim().toLowerCase();
    await gateway.connected();
    var sessionId = _agentSessions[norm];
    if (sessionId == null || sessionId.isEmpty) {
      final created = await gateway.call('session.create', {
        if (norm.isNotEmpty && norm != 'default') 'profile': agentName,
      });
      final id = created['session_id'] ?? created['id'];
      if (id is! String || id.isEmpty) {
        throw StateError('Gateway did not return a session id.');
      }
      sessionId = id;
      _agentSessions[norm] = sessionId;
    }

    final completer = Completer<String>();
    final buffer = StringBuffer();
    late final StreamSubscription<dynamic> sub;
    sub = gateway.events.listen((event) {
      if (event.sessionId != sessionId) return;
      if (event.type == 'assistant' || event.type == 'assistant_delta') {
        final delta =
            event.data['delta'] ?? event.data['text'] ?? event.data['content'];
        if (delta is String && delta.isNotEmpty) {
          if (event.type == 'assistant_delta') {
            buffer.write(delta);
          } else {
            buffer
              ..clear()
              ..write(delta);
          }
        }
        if (event.isComplete && !completer.isCompleted) {
          completer.complete(buffer.toString().trim());
        }
      } else if (event.type == 'turn_completed' || event.type == 'done') {
        final content = event.data['content'] ?? event.data['text'];
        if (content is String && content.isNotEmpty && buffer.isEmpty) {
          buffer.write(content);
        }
        if (!completer.isCompleted) {
          completer.complete(buffer.toString().trim());
        }
      } else if (event.type == 'error') {
        final msg =
            event.data['message']?.toString() ?? ngL.ng_bubbles_turn_failed;
        if (!completer.isCompleted) {
          completer.completeError(StateError(msg));
        }
      }
    });

    try {
      await gateway.call('session.prompt', {
        'session_id': sessionId,
        'text': prompt,
      });
      final text = await completer.future.timeout(
        const Duration(seconds: 90),
        onTimeout: () => buffer.toString().trim(),
      );
      return text.isNotEmpty ? text : 'Sent to $agentName.';
    } finally {
      await sub.cancel();
    }
  }

  void dispose() {
    _prefs.removeListener(_onPrefsChanged);
    unawaited(_platform.dismissBubbles());
  }
}
