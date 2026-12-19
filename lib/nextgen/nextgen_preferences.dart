// Device preferences for Ares (NextGen).
//
// Stores look/accent preferences, active connection/session tracking,
// notification routing signals, and idempotent one-time Classic preference
// migration.
import 'package:flutter/material.dart';
import '../core/agent_browser/agent_browser_platform.dart';
import '../core/services/android_auto_notifications.dart';
import '../core/render/latex_math_preference.dart';
import '../core/services/notification_approval_authority.dart';
import '../core/services/prompt_cache_ui_preference.dart';
import '../core/services/read_aloud_preference.dart';
import '../core/services/server_profile_switcher.dart';
import '../core/services/theme_preference.dart';
import '../core/services/turn_notification_service.dart'
    show WindowsToastTarget;
import '../core/theme/hermes_theme.dart';
import 'data/session_links.dart';
import 'data/kanban_block_notice_setting.dart';
import 'data/sidebar_attention_first_setting.dart';
import 'data/sidebar_shortcuts.dart';
import 'icon_scale.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A chat a notification tap asked NextGen to open, carrying its immutable
/// origin profile and optional account/mutation provenance.
typedef NgOpenRequest = ({
  String connectionId,
  String sessionId,
  String? profile,
  bool hasProfile,
  String? accountBinding,
  String? originMutation,
});

/// Set by the app root when a notification is tapped.
/// NextGen switches to the connection (and immutable origin profile), opens
/// the chat and clears it.
final ValueNotifier<NgOpenRequest?> nextGenOpenRequest = ValueNotifier(null);

/// A Free Models monitor alert a notification tap asked NextGen to open,
/// carrying its immutable origin connection, profile, and account provenance.
typedef NgFreeModelsOpenRequest = ({
  String connectionId,
  String? profile,
  bool hasProfile,
  String? accountBinding,
  String? originMutation,
  String? provider,
  String? modelId,
  String? filter,
});

/// Set by the app root when a Free Models notification is tapped.
final ValueNotifier<NgFreeModelsOpenRequest?> nextGenFreeModelsOpenRequest =
    ValueNotifier(null);

/// Routes a Free Models notification tap to NextGen without ever mutating
/// gateway/profile configuration.
bool routeFreeModelsNotificationToNextGen({
  required String? connectionId,
  String? profile,
  bool hasProfile = false,
  String? accountBinding,
  String? originMutation,
  String? provider,
  String? modelId,
  String? filter,
}) {
  if (connectionId == null || connectionId.isEmpty) return false;
  nextGenFreeModelsOpenRequest.value = (
    connectionId: connectionId,
    profile: normalizeServerProfile(profile),
    hasProfile: hasProfile,
    accountBinding: accountBinding,
    originMutation: originMutation,
    provider: provider,
    modelId: modelId,
    filter: filter,
  );
  return true;
}

/// Set by the app root when something owned by a connection (a quick-entry
/// hand-back waiting in the deep-link service or a connection-level
/// notification) must be shown there: NextGen switches to that connection and
/// clears it.
final ValueNotifier<String?> nextGenConnectionRequest = ValueNotifier(null);

/// Routes a notification tap to NextGen. Returns false when the payload names
/// no connection or chat.
WindowsToastTarget? pendingWindowsToastTarget;

bool routeNotificationToNextGen(
  String? connectionId,
  String? sessionId, {
  String? profile,
  bool hasProfile = false,
  String? accountBinding,
  String? originMutation,
  WindowsToastTarget? target,
}) {
  if (connectionId == null || connectionId.isEmpty) return false;
  if (sessionId == null || sessionId.isEmpty) return false;
  pendingWindowsToastTarget = target;
  nextGenOpenRequest.value = (
    connectionId: connectionId,
    sessionId: sessionId,
    profile: normalizeServerProfile(profile),
    hasProfile: hasProfile,
    accountBinding: accountBinding,
    originMutation: originMutation,
  );
  return true;
}

/// An approval answered from a notification's button.
/// Requires a validated [NotificationApprovalAuthority] bound to the exact
/// origin connection, profile, credentials, and mutation epoch.
typedef NgNotificationAnswer = ({
  String connectionId,
  String? profile,
  bool hasProfile,
  String? sessionId,
  String requestId,
  String choice,
  NotificationApprovalAuthority authority,
});

/// Set by the app root when an approval notification's button is pressed;
/// NextGen answers the request on the owning profile's socket and clears it.
final ValueNotifier<NgNotificationAnswer?> nextGenNotificationAnswer =
    ValueNotifier(null);

/// Routes an approval button to NextGen; rejects when validated [authority]
/// proof is missing or no longer current.
bool routeNotificationAnswerToNextGen({
  required String? connectionId,
  String? profile,
  bool hasProfile = false,
  required String? sessionId,
  required String? requestId,
  required String? choice,
  required NotificationApprovalAuthority? authority,
}) {
  if (connectionId == null || connectionId.isEmpty) return false;
  if (requestId == null || requestId.isEmpty || choice == null) return false;
  if (authority == null || !authority.isCurrent) return false;
  if (authority.connectionId != connectionId) return false;
  nextGenNotificationAnswer.value = (
    connectionId: connectionId,
    profile: normalizeServerProfile(profile),
    hasProfile: hasProfile,
    sessionId: sessionId,
    requestId: requestId,
    choice: choice,
    authority: authority,
  );
  return true;
}

/// Whether a NextGen turn is running, so the app root keeps the process up
/// (its foreground service) while the app is in the background, as Kyllene's
/// ChatService does.
final ValueNotifier<bool> nextGenTurnActive = ValueNotifier(false);

/// Whether the collapsible Agents section is shown in the NextGen sessions
/// sidebar. Default ON; loaded at startup by [NextGenPreferences.load].
final ValueNotifier<bool> nextGenSidebarAgentsEnabled = ValueNotifier(true);

/// Presentation order: groups before individual agents. Backed up with the
/// other sidebar layout settings; does not change group membership.
final ValueNotifier<bool> nextGenSidebarGroupsFirst = ValueNotifier(true);

enum NgHistoryLinePosition { right, left, off }

/// Physical side of the conversation history rail; presentation only.
final ValueNotifier<NgHistoryLinePosition> nextGenHistoryLinePosition =
    ValueNotifier(NgHistoryLinePosition.right);

/// Whether a chat shows the Host browser bar above the composer while Hermes
/// uses the browser on its own computer. Default ON.
final ValueNotifier<bool> nextGenHostBrowserInChat = ValueNotifier(true);

/// Whether an assistant reply shows one bubble per message it sent between
/// tool calls (with its own Copy) instead of one bubble per turn. Default
/// OFF; loaded at startup by [NextGenPreferences.load].
final ValueNotifier<bool> nextGenSeparateReplyBubbles = ValueNotifier(false);

/// Whether a streaming reply stops at its first line once that line reaches
/// the top of the chat, instead of following the newest text. Default ON.
final ValueNotifier<bool> nextGenReplyStartInView = ValueNotifier(true);

/// Whether replies that need the reader get the "Asking you" frame.
/// Default ON. Presentation only; it does not change what was sent.
final ValueNotifier<bool> asksYouHighlightEnabled = ValueNotifier(true);

/// Whether the user has consented to Discover contacting public extension
/// directories. Default OFF until the one-time notice is accepted.
final ValueNotifier<bool> nextGenDiscoverNoticeAccepted = ValueNotifier(false);

/// The accents NextGen offers (Kyllene's palette: one blue, five others).
enum NgAccent { blue, violet, green, orange, pink, teal }

/// Look-and-feel settings for NextGen, observed by its theme.
class NextGenLook extends ChangeNotifier {
  NextGenLook({
    this.themeMode = ThemeMode.system,
    this.accent = NgAccent.blue,
    this.pureBlack = false,
    this.glow = true,
  });
  static final NextGenLook instance = NextGenLook();

  ThemeMode themeMode;
  NgAccent accent;
  bool pureBlack;

  /// Soft coloured light behind the top of each screen.
  bool glow;

  /// "Match system": the accent follows the platform colour (#544).
  bool matchSystem = false;

  /// The platform accent seed once read; null where the platform has none.
  Color? systemSeed;

  void updateSystemSeed(Color? seed) {
    if (seed != systemSeed) _apply(() => systemSeed = seed);
  }

  void _apply(void Function() change) {
    change();
    notifyListeners();
  }

  /// Lets a bulk re-read (a configuration import, for one) broadcast the
  /// refreshed look after assigning the fields directly.
  void notifyRestyled() => notifyListeners();
}

abstract final class NextGenPreferences {
  static const enabledKey = 'nextgen_enabled';
  static const currentConnectionKey = 'nextgen_current_connection';
  static const themeModeKey = 'nextgen_theme_mode';
  static const accentKey = 'nextgen_accent';
  static const pureBlackKey = 'nextgen_pure_black';
  static const glowKey = 'nextgen_glow';
  static const wheelModelPickerKey = 'nextgen_wheel_model_picker';
  static const sidebarAgentsKey = 'nextgen_sidebar_agents';
  static const hostBrowserInChatKey = 'nextgen_host_browser_in_chat';
  static const replyStartInViewKey = 'nextgen_reply_start_in_view';
  static const asksYouHighlightKey = 'nextgen_asks_you_highlight';
  static const sidebarAgentsCollapsedKey = 'nextgen_sidebar_agents_collapsed';
  static const sidebarCollapsedAgentsKeyPrefix =
      'nextgen_sidebar_agents_folded.';
  static const sidebarGroupsCollapsedKeyPrefix =
      'nextgen.sidebar.groups_collapsed.';
  static const discoverNoticeAcceptedKey = 'nextgen_discover_notice_accepted';
  static const starredModelsKey = 'nextgen_starred_models';
  static const recentModelsKey = 'nextgen_recent_models';
  static const chatToolbarActionsKey = 'nextgen_chat_toolbar_actions';
  static const chatToolbarCustomisableKey = 'nextgen_chat_toolbar_customisable';
  static bool chatToolbarCustomisable(SharedPreferences prefs) =>
      prefs.getBool(chatToolbarCustomisableKey) ?? true;
  static const chatToolbarShowTitleKey = 'nextgen_chat_toolbar_show_title';
  static bool chatToolbarShowTitle(SharedPreferences prefs) =>
      prefs.getBool(chatToolbarShowTitleKey) ?? true;
  static const lastSessionKeyPrefix = 'nextgen_last_session.';

  /// The connection manager's saved-connection list.
  static const savedConnectionsKey = 'saved_connections';

  /// Classic HomeScreen's last-opened connection preference key.
  static const classicLastConnectionKey = 'last_connection_id';

  /// Maps a Classic [HermesPalette] to its closest NextGen [NgAccent].
  static NgAccent mapClassicPalette(HermesPalette palette) => switch (palette) {
    HermesPalette.blue => NgAccent.blue,
    HermesPalette.purple || HermesPalette.indigo => NgAccent.violet,
    HermesPalette.green => NgAccent.green,
    HermesPalette.orange || HermesPalette.gold => NgAccent.orange,
    HermesPalette.pink || HermesPalette.red => NgAccent.pink,
    HermesPalette.teal || HermesPalette.cyan => NgAccent.teal,
  };

  /// Idempotently copies matching Classic preferences into NextGen keys when
  /// the corresponding NextGen preference is absent. Explicit NextGen values
  /// always win, and original Classic keys are preserved non-destructively.
  static Future<void> migrateFromClassic(SharedPreferences prefs) async {
    if (!prefs.containsKey(themeModeKey)) {
      final classicMode = prefs.get(ThemePreferenceStore.modeKey);
      if (classicMode == 'light' ||
          classicMode == 'dark' ||
          classicMode == 'system') {
        await prefs.setString(themeModeKey, classicMode as String);
      }
    }
    if (!prefs.containsKey(accentKey)) {
      final classicPaletteName = prefs.get(ThemePreferenceStore.paletteKey);
      if (classicPaletteName is String) {
        final match = HermesPalette.values
            .where((p) => p.name == classicPaletteName)
            .firstOrNull;
        if (match != null) {
          await prefs.setString(accentKey, mapClassicPalette(match).name);
        }
      }
    }
    if (!prefs.containsKey(currentConnectionKey)) {
      final classicLast = prefs.get(classicLastConnectionKey);
      if (classicLast is String && classicLast.trim().isNotEmpty) {
        await prefs.setString(currentConnectionKey, classicLast.trim());
      }
    }
  }

  /// Reads every NextGen preference into memory. Synchronous: the shared
  /// [SharedPreferences] instance is already loaded at startup.
  static void load(SharedPreferences prefs) {
    final look = NextGenLook.instance;
    final rawMode =
        prefs.getString(themeModeKey) ??
        (prefs.get(ThemePreferenceStore.modeKey) is String
            ? prefs.get(ThemePreferenceStore.modeKey) as String
            : null);
    look.themeMode = switch (rawMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final rawAccent = prefs.getString(accentKey);
    look.matchSystem = rawAccent == systemAccentValue;
    if (rawAccent != null) {
      look.accent = NgAccent.values.firstWhere(
        (a) => a.name == rawAccent,
        orElse: () => NgAccent.blue,
      );
    } else {
      final classicPalette = prefs.get(ThemePreferenceStore.paletteKey);
      final match = classicPalette is String
          ? HermesPalette.values
                .where((p) => p.name == classicPalette)
                .firstOrNull
          : null;
      look.accent = match != null ? mapClassicPalette(match) : NgAccent.blue;
    }
    look.pureBlack = prefs.getBool(pureBlackKey) ?? false;
    look.glow = prefs.getBool(glowKey) ?? true;
    nextGenSidebarAgentsEnabled.value = showSidebarAgents(prefs);
    nextGenSidebarGroupsFirst.value = sidebarGroupsFirst(prefs);
    loadSidebarShortcuts(prefs);
    nextGenHistoryLinePosition.value = historyLinePosition(prefs);
    nextGenHostBrowserInChat.value = hostBrowserInChat(prefs);
    nextGenSeparateReplyBubbles.value = separateReplyBubbles(prefs);
    nextGenReplyStartInView.value = replyStartInView(prefs);
    asksYouHighlightEnabled.value = asksYouHighlight(prefs);
    nextGenKanbanBlockNotice.value = ngKanbanBlockNoticeEnabled(prefs);
    nextGenSidebarAttentionFirst.value = ngSidebarAttentionFirstEnabled(prefs);
    nextGenDiscoverNoticeAccepted.value = discoverNoticeAccepted(prefs);
    AgentBrowserPlatform.enabledNotifier.value = agentBrowserEnabled(prefs);
    PromptCacheUiPreferenceStore.loadFromPrefs(prefs);
    AndroidAutoNotifications.loadFromPrefs(prefs);
    ReadAloudPreferenceStore.loadFromPrefs(prefs);
    LatexMathPreference.loadFromPrefs(prefs);
    NgSessionLinksPreference.loadFromPrefs(prefs);
    NgIconScale.load(prefs);
  }

  static String? currentConnectionId(SharedPreferences prefs) =>
      prefs.getString(currentConnectionKey);

  static Future<void> setCurrentConnectionId(
    SharedPreferences prefs,
    String? id,
  ) => id == null
      ? prefs.remove(currentConnectionKey)
      : prefs.setString(currentConnectionKey, id);

  static Future<void> setThemeMode(
    SharedPreferences prefs,
    ThemeMode mode,
  ) async {
    NextGenLook.instance._apply(() => NextGenLook.instance.themeMode = mode);
    await prefs.setString(themeModeKey, mode.name);
  }

  static Future<void> setAccent(
    SharedPreferences prefs,
    NgAccent accent,
  ) async {
    NextGenLook.instance._apply(() {
      NextGenLook.instance.accent = accent;
      NextGenLook.instance.matchSystem = false;
    });
    await prefs.setString(accentKey, accent.name);
  }

  /// Stored in [accentKey]; builds without "Match system" read it as blue.
  static const systemAccentValue = 'system';

  /// Follows the platform accent; blue (the default) where there is none.
  static Future<void> setMatchSystem(SharedPreferences prefs) async {
    NextGenLook.instance._apply(() {
      NextGenLook.instance.accent = NgAccent.blue;
      NextGenLook.instance.matchSystem = true;
    });
    await prefs.setString(accentKey, systemAccentValue);
  }

  static Future<void> setPureBlack(SharedPreferences prefs, bool value) async {
    NextGenLook.instance._apply(() => NextGenLook.instance.pureBlack = value);
    await prefs.setBool(pureBlackKey, value);
  }

  static Future<void> setGlow(SharedPreferences prefs, bool value) async {
    NextGenLook.instance._apply(() => NextGenLook.instance.glow = value);
    await prefs.setBool(glowKey, value);
  }

  static Future<void> setWheelModelPicker(
    SharedPreferences prefs,
    bool value,
  ) => prefs.setBool(wheelModelPickerKey, value);

  static const historyLinePositionKey = 'nextgen_history_line_position';

  static NgHistoryLinePosition historyLinePosition(SharedPreferences prefs) {
    final raw = prefs.get(historyLinePositionKey);
    return NgHistoryLinePosition.values
            .where((position) => position.name == raw)
            .firstOrNull ??
        NgHistoryLinePosition.right;
  }

  static Future<void> setHistoryLinePosition(
    SharedPreferences prefs,
    NgHistoryLinePosition position,
  ) async {
    nextGenHistoryLinePosition.value = position;
    await prefs.setString(historyLinePositionKey, position.name);
  }

  static const sidebarGroupsFirstKey = 'nextgen_sidebar_groups_first';

  static bool sidebarGroupsFirst(SharedPreferences prefs) =>
      prefs.get(sidebarGroupsFirstKey) is bool
      ? prefs.get(sidebarGroupsFirstKey) as bool
      : true;

  static Future<void> setSidebarGroupsFirst(
    SharedPreferences prefs,
    bool value,
  ) async {
    nextGenSidebarGroupsFirst.value = value;
    await prefs.setBool(sidebarGroupsFirstKey, value);
  }

  static bool showSidebarAgents(SharedPreferences prefs) {
    try {
      return prefs.getBool(sidebarAgentsKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setShowSidebarAgents(
    SharedPreferences prefs,
    bool value,
  ) async {
    nextGenSidebarAgentsEnabled.value = value;
    await prefs.setBool(sidebarAgentsKey, value);
  }

  static bool hostBrowserInChat(SharedPreferences prefs) {
    try {
      return prefs.getBool(hostBrowserInChatKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setHostBrowserInChat(
    SharedPreferences prefs,
    bool value,
  ) async {
    nextGenHostBrowserInChat.value = value;
    await prefs.setBool(hostBrowserInChatKey, value);
  }

  static const separateReplyBubblesKey = 'nextgen_separate_reply_bubbles';

  static bool separateReplyBubbles(SharedPreferences prefs) {
    try {
      return prefs.getBool(separateReplyBubblesKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setSeparateReplyBubbles(
    SharedPreferences prefs,
    bool value,
  ) async {
    nextGenSeparateReplyBubbles.value = value;
    await prefs.setBool(separateReplyBubblesKey, value);
  }

  static bool replyStartInView(SharedPreferences prefs) {
    try {
      return prefs.getBool(replyStartInViewKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setReplyStartInView(
    SharedPreferences prefs,
    bool value,
  ) async {
    nextGenReplyStartInView.value = value;
    await prefs.setBool(replyStartInViewKey, value);
  }

  static bool asksYouHighlight(SharedPreferences prefs) {
    try {
      return prefs.getBool(asksYouHighlightKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setAsksYouHighlight(
    SharedPreferences prefs,
    bool value,
  ) async {
    asksYouHighlightEnabled.value = value;
    await prefs.setBool(asksYouHighlightKey, value);
  }

  static bool sidebarAgentsCollapsed(SharedPreferences prefs) {
    try {
      return prefs.getBool(sidebarAgentsCollapsedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setSidebarAgentsCollapsed(
    SharedPreferences prefs,
    bool collapsed,
  ) async {
    try {
      await prefs.setBool(sidebarAgentsCollapsedKey, collapsed);
    } catch (_) {
      // Collapse state still holds for this visit if storage fails.
    }
  }

  static bool discoverNoticeAccepted(SharedPreferences prefs) {
    try {
      return prefs.getBool(discoverNoticeAcceptedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setDiscoverNoticeAccepted(
    SharedPreferences prefs,
    bool accepted,
  ) async {
    nextGenDiscoverNoticeAccepted.value = accepted;
    try {
      await prefs.setBool(discoverNoticeAcceptedKey, accepted);
    } catch (_) {
      // Best-effort persistence; session state still holds.
    }
  }

  static List<String> starredModels(SharedPreferences prefs) =>
      prefs.getStringList(starredModelsKey) ?? const [];

  static Future<void> setStarredModels(
    SharedPreferences prefs,
    List<String> keys,
  ) => prefs.setStringList(starredModelsKey, keys);

  static List<String> recentModels(SharedPreferences prefs) =>
      prefs.getStringList(recentModelsKey) ?? const [];

  static Future<void> pushRecentModel(SharedPreferences prefs, String key) {
    final next = [key, ...recentModels(prefs).where((k) => k != key)];
    return prefs.setStringList(recentModelsKey, next.take(6).toList());
  }

  static const reopenKey = 'nextgen_reopen_last_chat';
  static bool reopenLastChat(SharedPreferences prefs) =>
      prefs.getBool(reopenKey) ?? true;
  static const highlightRepliesKey = 'nextgen_highlight_replies';
  static bool highlightReplies(SharedPreferences prefs) =>
      prefs.getBool(highlightRepliesKey) ?? true;
  static const agentBrowserEnabledKey = AgentBrowserPlatform.enabledPrefKey;
  static bool agentBrowserEnabled(SharedPreferences prefs) =>
      prefs.getBool(agentBrowserEnabledKey) ?? false;
  static Future<void> setAgentBrowserEnabled(
    SharedPreferences prefs,
    bool value,
  ) => AgentBrowserPlatform.instance.setEnabled(value, prefs);
  static const _lastSessionOwnerPrefix = 'nextgen_last_session_owner.';
  static const _defaultProfileMarker = '__default__';

  static String _lastSessionProfileSlot(String? profile) =>
      normalizeServerProfile(profile) ?? _defaultProfileMarker;

  static String _lastSessionScopedKey(String connectionId, String? profile) {
    final slot = _lastSessionProfileSlot(profile);
    return '$lastSessionKeyPrefix$connectionId::profile:${Uri.encodeComponent(slot)}';
  }

  static String? launchSession(
    SharedPreferences prefs,
    String connectionId, {
    String? profile,
    String? requested,
  }) =>
      requested ??
      (reopenLastChat(prefs)
          ? lastSession(prefs, connectionId, profile: profile, scopedOnly: true)
          : null);

  /// The chat NextGen last had open on [connectionId] (and [profile]),
  /// reopened on launch.
  ///
  /// When [scopedOnly] is false (default, used by connection-level callers
  /// that do not pass [profile]), reads the profile-scoped key if [profile]
  /// is supplied, or the active-connection mirror when omitted. When
  /// [scopedOnly] is true, reads strictly for [profile] (falling back to the
  /// legacy unscoped key only when no other profile owns it).
  static String? lastSession(
    SharedPreferences prefs,
    String connectionId, {
    String? profile,
    bool scopedOnly = false,
  }) {
    if (!scopedOnly && profile == null) {
      return prefs.getString('$lastSessionKeyPrefix$connectionId');
    }
    final slot = _lastSessionProfileSlot(profile);
    final scopedKey = _lastSessionScopedKey(connectionId, profile);
    final scoped = prefs.getString(scopedKey);
    if (scoped != null) return scoped;
    final owner = prefs.getString('$_lastSessionOwnerPrefix$connectionId');
    if (owner == null && profile == null) {
      return prefs.getString('$lastSessionKeyPrefix$connectionId');
    }
    if (owner == slot) {
      return prefs.getString('$lastSessionKeyPrefix$connectionId');
    }
    return null;
  }

  static Future<void> setLastSession(
    SharedPreferences prefs,
    String connectionId,
    String? sessionId, {
    String? profile,
  }) async {
    final slot = _lastSessionProfileSlot(profile);
    final scopedKey = _lastSessionScopedKey(connectionId, profile);
    final mirrorKey = '$lastSessionKeyPrefix$connectionId';
    final ownerKey = '$_lastSessionOwnerPrefix$connectionId';
    if (sessionId == null) {
      await prefs.remove(scopedKey);
      if (prefs.getString(ownerKey) == slot ||
          (prefs.getString(ownerKey) == null && profile == null)) {
        await prefs.remove(mirrorKey);
      }
      await prefs.setString(ownerKey, slot);
    } else {
      await prefs.setString(scopedKey, sessionId);
      await prefs.setString(mirrorKey, sessionId);
      await prefs.setString(ownerKey, slot);
    }
  }
}
