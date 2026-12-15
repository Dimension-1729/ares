// NextGen settings: the gateway you're signed in to (with Kyllene's staged
// connection check), saved gateways, appearance, and the NextGen switch.
import '../../core/bubbles/agent_bubbles_prefs.dart';
import '../../core/bubbles/agent_bubbles_settings_card.dart';
import '../../core/desktop/desktop_os.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n.dart';
import '../../core/free_models/free_models_entry.dart';
import '../../core/parked_automotive.dart';
import '../../core/models/connection.dart';
import '../../core/screens/model_picker_settings_screen.dart';
import '../../core/screens/settings_screen.dart';
import '../../core/settings/settings_browser.dart';
import '../../core/services/android_auto_notifications.dart';
import '../../core/services/notification_prefs.dart';
import '../../core/services/session_source_filter_preference.dart';
import '../../core/services/verbose_mode_preference.dart';
import '../../core/widgets/completion_sound_settings.dart';
import '../../core/utils/platform_capabilities.dart';
import '../../core/services/turn_notification_service.dart';
import '../../core/services/hermes_sign_in.dart';
import '../../core/services/server_profile_switcher.dart';
import '../../core/widgets/server_profile_sheet.dart';
import '../data/connection_check.dart';
import '../../core/widgets/gateway_wake_controls.dart';
import '../../core/services/tailnet_runtime.dart';
import '../../core/widgets/tailnet_connection_card.dart';
import '../../core/widgets/voice_live_controls.dart';
import '../nextgen_preferences.dart';
import '../theme/nextgen_theme.dart';
import '../../core/services/local_runtime_platform.dart';
import '../../core/services/phone_use_platform.dart';
import '../data/local_background_controller.dart';
import 'cloud_providers_page.dart';
import 'host_browser_page.dart';
import 'kanban_block_notice_settings.dart';
import 'local_runtime_screen.dart';
import 'mobile_connector_card.dart';
import 'push_previews_settings.dart';
import 'agent_browser_settings.dart';
import 'android_auto_settings.dart';
import 'chat_toolbar_settings.dart';
import 'gateway_label.dart';
import 'icon_scale_setting.dart';
import 'phone_use_settings.dart';
import 'render_settings.dart';
import 'models_page.dart';
import 'nextgen_scope.dart';
import 'reply_bubbles_setting.dart';
import 'sidebar_attention_first_settings.dart';
import 'sidebar_shortcuts_ui.dart';
import 'widgets.dart';
import '../nextgen_l10n.dart';
import 'system_accent_option.dart';

class NgSettingsPage extends StatefulWidget {
  const NgSettingsPage({
    super.key,
    this.initialCategory,
    this.initialTarget,
    this.catalogueBuilder,
    this.localBackground,
  });
  final SettingsCategory? initialCategory;
  final String? initialTarget;

  /// Reads the available items without opening controls or probing services.
  final Widget Function(List<SettingsItem>)? catalogueBuilder;

  /// Overrides [LocalCloudBackgroundController.instance] (tests).
  final LocalCloudBackgroundController? localBackground;

  @override
  State<NgSettingsPage> createState() => _NgSettingsPageState();
}

class _NgSettingsPageState extends State<NgSettingsPage> {
  ConnectionReport? _report;
  bool _checking = false;
  String? _signedInAs;
  Object? _owner;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.catalogueBuilder != null) return;
    final gateway = NgScope.of(context).gateway;
    if (identical(_owner, gateway)) return;
    _owner = gateway;
    _generation++;
    _signedInAs = null;
    _report = null;
    _checking = false;
    final localCtrl =
        NgScope.of(context).localRuntime ?? LocalRuntimeController.instance;
    if ((isAnyLocalRuntimeEnabled ||
            NgScope.of(context).localRuntime != null) &&
        !localCtrl.initialized) {
      unawaited(localCtrl.refresh());
    }
    final background =
        widget.localBackground ?? LocalCloudBackgroundController.instance;
    if (localCtrl.desktopService == null &&
        (isLocalRuntimeBuild || NgScope.of(context).localRuntime != null) &&
        !background.loaded &&
        !background.busy) {
      unawaited(background.load());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_owner, gateway)) _loadMe();
    });
  }

  Future<void> _loadMe() async {
    final gateway = NgScope.of(context).gateway;
    final generation = _generation;
    if (!isParkedAutomotive) unawaited(gateway.voiceLiveMode.refresh());
    if (!isParkedAutomotive && gateway.state.isConnected) {
      unawaited(gateway.wakeWord.refreshStatus());
      unawaited(gateway.wakeWord.refreshClientInputDevices());
    }
    try {
      final res = await gateway.dashboard.apiRequest('GET', 'auth/me');
      if (res.statusCode == 200 && mounted && generation == _generation) {
        final user = AuthUser.fromJson(
          Map<String, dynamic>.from(jsonDecode(res.body) as Map),
        );
        setState(() => _signedInAs = user.label);
      }
    } catch (_) {
      // Shown as unknown.
    }
  }

  Future<void> _check() async {
    final conn = NgScope.of(context).connection;
    final generation = _generation;
    setState(() {
      _checking = true;
      _report = null;
    });
    final report = await runConnectionCheck(
      conn,
      onProgress: (r) {
        if (mounted && generation == _generation) setState(() => _report = r);
      },
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _checking = false;
      _report = report;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = NgScope.of(context);
    final conn = scope.connection;
    return ListenableBuilder(
      listenable: Listenable.merge([
        NextGenLook.instance,
        TailnetRuntime.instance,
      ]),
      builder: (context, _) {
        final c = NgColors.of(context);
        final look = NextGenLook.instance;
        // A compiled flag is not a native capability probe (e.g. on desktop).
        // Do not mount credential-reading controls until the bridge is ready.
        final tailnetAvailable = TailnetRuntime.instance.nativeSupportPresent;
        final canManageTailnet = tailnetAvailable || conn.tailnetEnabled;
        final brightness = Theme.of(context).brightness;
        return SettingsScreen(
          connection: conn,
          dashboardClient: scope.gateway.dashboard,
          connectionManager: scope.connManager,
          initialCategory: widget.initialCategory,
          initialTarget: widget.initialTarget,
          catalogueBuilder: widget.catalogueBuilder,
          extraItems: [
            SettingsItem(
              id: 'ng.theme',
              category: SettingsCategory.appearance,
              title: (l) => l.ng_theme,
              terms: (l) => '${l.ng_accent} ${l.ng_misc_accent_match_system}',
              summary: (l) =>
                  '${l.ng_theme}: ${switch (look.themeMode) {
                    ThemeMode.light => l.ng_light,
                    ThemeMode.dark => l.ng_dark,
                    ThemeMode.system => l.ng_system,
                  }}',
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NgSectionLabel(ngL.ng_appearance),
                  NgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ngL.ng_theme,
                          style: NgType.label.copyWith(color: c.text2),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<ThemeMode>(
                          key: const ValueKey('ng-theme-mode'),
                          showSelectedIcon: false,
                          style: const ButtonStyle(
                            minimumSize: WidgetStatePropertyAll(Size(48, 48)),
                          ),
                          segments: [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text(ngL.ng_system),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text(ngL.ng_light),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text(ngL.ng_dark),
                            ),
                          ],
                          selected: {look.themeMode},
                          onSelectionChanged: (m) =>
                              NextGenPreferences.setThemeMode(
                                scope.prefs,
                                m.single,
                              ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          ngL.ng_accent,
                          style: NgType.label.copyWith(color: c.text2),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final a in NgAccent.values)
                              Semantics(
                                selected: !look.matchSystem && a == look.accent,
                                child: IconButton(
                                  tooltip: switch (a) {
                                    NgAccent.blue => ngL.theme_palette_blue,
                                    NgAccent.violet => ngL.theme_palette_purple,
                                    NgAccent.green => ngL.theme_palette_green,
                                    NgAccent.orange => ngL.theme_palette_orange,
                                    NgAccent.pink => ngL.theme_palette_pink,
                                    NgAccent.teal => ngL.theme_palette_teal,
                                  },
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  onPressed: () => NextGenPreferences.setAccent(
                                    scope.prefs,
                                    a,
                                  ),
                                  icon: CircleAvatar(
                                    radius: 18,
                                    backgroundColor: ngAccentSwatch(
                                      a,
                                      brightness,
                                    ),
                                    child: !look.matchSystem && a == look.accent
                                        ? Icon(
                                            Icons.check,
                                            size: 18,
                                            color: c.onAccent,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            NgSystemAccentOption(
                              prefs: scope.prefs,
                              brightness: brightness,
                            ),
                          ],
                        ),
                        const NgSystemAccentCaption(),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(ngL.ng_pure_black),
                          subtitle: Text(
                            ngL.ng_dark_theme_uses_true_black_oled,
                          ),
                          value: look.pureBlack,
                          onChanged: (v) =>
                              NextGenPreferences.setPureBlack(scope.prefs, v),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(ngL.ng_glow),
                          subtitle: Text(
                            ngL.ng_soft_accent_light_behind_each_screen,
                          ),
                          value: look.glow,
                          onChanged: (v) =>
                              NextGenPreferences.setGlow(scope.prefs, v),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SettingsItem(
              id: 'ng.scaleIcons',
              category: SettingsCategory.appearance,
              title: (l) => l.ng_shell_scale_icons,
              summary: (l) => l.ng_shell_scale_icons_hint,
              builder: (_) => NgIconScaleSetting(prefs: scope.prefs),
            ),
            SettingsItem(
              id: 'ng.wheelModelPicker',
              category: SettingsCategory.appearance,
              title: (l) => l.ng_wheel_model_picker,
              summary: (l) => l.ng_wheel_model_picker_summary,
              builder: (_) => NgCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile.adaptive(
                  key: const ValueKey('ng-wheel-model-picker-setting'),
                  contentPadding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
                  title: Text(
                    ngL.ng_wheel_model_picker,
                    style: NgType.body.copyWith(color: c.text),
                  ),
                  subtitle: Text(
                    ngL.ng_wheel_model_picker_summary,
                    style: NgType.bodySmall.copyWith(color: c.text3),
                  ),
                  value:
                      scope.prefs.getBool(
                        NextGenPreferences.wheelModelPickerKey,
                      ) ??
                      true,
                  onChanged: (value) async {
                    await NextGenPreferences.setWheelModelPicker(
                      scope.prefs,
                      value,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ),
            ),
            ngSeparateReplyBubblesSettingsItem(scope.prefs),
            SettingsItem(
              id: 'ng.chat.toolbar',
              category: SettingsCategory.chat,
              title: (l) => l.ng_chat_toolbar_actions,
              summary: (l) => l.ng_chat_toolbar_actions_hint,
              terms: (l) =>
                  '${l.ng_shell_toolbar_customisable} ${l.ng_shell_toolbar_show_title}',
              builder: (_) => NgChatToolbarSettingsCard(prefs: scope.prefs),
            ),
            SettingsItem(
              id: 'ng.chat.hostBrowser',
              category: SettingsCategory.chat,
              title: (l) => l.ng_host_browser_chat_setting_title,
              summary: (l) => l.ng_host_browser_chat_setting_subtitle,
              terms: (l) =>
                  '${l.ng_host_browser_title} ${l.ng_host_browser_chat_setting_title} camofox',
              builder: (_) => ValueListenableBuilder<bool>(
                valueListenable: nextGenHostBrowserInChat,
                builder: (context, enabled, _) => Card(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SwitchListTile(
                        key: const ValueKey('ng-host-browser-chat-setting'),
                        title: Text(ngL.ng_host_browser_chat_setting_title),
                        subtitle: Text(
                          ngL.ng_host_browser_chat_setting_subtitle,
                        ),
                        value: enabled,
                        onChanged: (value) async {
                          await NextGenPreferences.setHostBrowserInChat(
                            scope.prefs,
                            value,
                          );
                        },
                      ),
                      // The page checks the server and offers the install;
                      // this row itself asks the server nothing.
                      ListTile(
                        key: const ValueKey('ng-host-browser-setup-link'),
                        title: Text(ngL.ng_host_browser_setup_link),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NgHostBrowserPage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ngKanbanBlockNoticeSettingsItem(scope.prefs),
            SettingsItem(
              id: 'ng.chat.sidebarAgents',
              category: SettingsCategory.chat,
              title: (l) => l.ng_sidebar_agents_setting_title,
              summary: (l) => l.ng_sidebar_agents_setting_subtitle,
              terms: (l) =>
                  '${l.ng_agents} ${l.ng_sidebar_agents_group_chats} ${l.ng_sidebar_agents_sessions} ${l.ng_sidebar_agents_setting_title}',
              builder: (_) => ValueListenableBuilder<bool>(
                valueListenable: nextGenSidebarAgentsEnabled,
                builder: (context, enabled, _) => Card(
                  child: SwitchListTile(
                    key: const ValueKey('ng-sidebar-agents-setting'),
                    title: Text(ngL.ng_sidebar_agents_setting_title),
                    subtitle: Text(ngL.ng_sidebar_agents_setting_subtitle),
                    value: enabled,
                    onChanged: (value) async {
                      await NextGenPreferences.setShowSidebarAgents(
                        scope.prefs,
                        value,
                      );
                    },
                  ),
                ),
              ),
            ),
            SettingsItem(
              id: 'ng.chat.sidebarOrder',
              category: SettingsCategory.chat,
              title: (l) => l.ng_sidebar_order,
              summary: (l) => l.ng_sidebar_groups_first,
              terms: (l) =>
                  '${l.ng_sidebar_agents_first} ${l.ng_sidebar_agents_group_chats}',
              builder: (_) => ValueListenableBuilder<bool>(
                valueListenable: nextGenSidebarGroupsFirst,
                builder: (context, groupsFirst, _) => Card(
                  child: ListTile(
                    key: const ValueKey('ng-sidebar-order-setting'),
                    title: Text(ngL.ng_sidebar_order),
                    subtitle: Text(
                      groupsFirst
                          ? ngL.ng_sidebar_groups_first
                          : ngL.ng_sidebar_agents_first,
                    ),
                    trailing: PopupMenuButton<bool>(
                      key: const ValueKey('ng-sidebar-order-menu'),
                      tooltip: ngL.ng_sidebar_order,
                      initialValue: groupsFirst,
                      onSelected: (value) =>
                          NextGenPreferences.setSidebarGroupsFirst(
                            scope.prefs,
                            value,
                          ),
                      itemBuilder: (_) => [
                        CheckedPopupMenuItem(
                          value: true,
                          checked: groupsFirst,
                          child: Text(ngL.ng_sidebar_groups_first),
                        ),
                        CheckedPopupMenuItem(
                          value: false,
                          checked: !groupsFirst,
                          child: Text(ngL.ng_sidebar_agents_first),
                        ),
                      ],
                      icon: const Icon(Icons.swap_vert),
                    ),
                  ),
                ),
              ),
            ),
            SettingsItem(
              id: 'ng.chat.highlightReplies',
              category: SettingsCategory.chat,
              title: (l) => l.ng_highlight_replies,
              summary: (l) => l.ng_highlight_replies_hint,
              builder: (_) => Card(
                child: SwitchListTile(
                  key: const ValueKey('ng-highlight-replies'),
                  title: Text(ngL.ng_highlight_replies),
                  subtitle: Text(ngL.ng_highlight_replies_hint),
                  value: NextGenPreferences.highlightReplies(scope.prefs),
                  onChanged: (value) async {
                    await scope.prefs.setBool(
                      NextGenPreferences.highlightRepliesKey,
                      value,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ),
            ),
            SettingsItem(
              id: 'ng.chat.typesetMaths',
              category: SettingsCategory.chat,
              title: (l) => l.ng_render_typeset_maths,
              summary: (l) => l.ng_render_typeset_maths_hint,
              terms: (l) => '${l.ng_render_typeset_maths_hint} latex tex math',
              builder: (_) => NgTypesetMathsSetting(prefs: scope.prefs),
            ),
            SettingsItem(
              id: 'ng.chat.sessionLinks',
              category: SettingsCategory.chat,
              title: (l) => l.ng_render_session_links,
              summary: (l) => l.ng_render_session_links_hint,
              terms: (l) =>
                  '${l.ng_render_session_links_hint} workstream conduit',
              builder: (_) => NgSessionLinksSetting(prefs: scope.prefs),
            ),
            SettingsItem(
              id: 'ng.chat.replyStartInView',
              category: SettingsCategory.chat,
              title: (l) => l.ng_scroll_reply_start_title,
              summary: (l) => l.ng_scroll_reply_start_hint,
              terms: (l) => l.ng_scroll_reply_start_hint,
              builder: (_) => ValueListenableBuilder<bool>(
                valueListenable: nextGenReplyStartInView,
                builder: (context, enabled, _) => Card(
                  child: SwitchListTile(
                    key: const ValueKey('ng-reply-start-in-view'),
                    title: Text(ngL.ng_scroll_reply_start_title),
                    subtitle: Text(ngL.ng_scroll_reply_start_hint),
                    value: enabled,
                    onChanged: (value) =>
                        NextGenPreferences.setReplyStartInView(
                          scope.prefs,
                          value,
                        ),
                  ),
                ),
              ),
            ),
            SettingsItem(
              id: 'ng.chat.reopen',
              category: SettingsCategory.chat,
              title: (l) => l.settings_reopen_chat,
              builder: (_) => Card(
                child: SwitchListTile(
                  key: const ValueKey('ng-reopen-chat'),
                  title: Text(ngL.settings_reopen_chat),
                  subtitle: Text(ngL.settings_reopen_chat_hint),
                  value: NextGenPreferences.reopenLastChat(scope.prefs),
                  onChanged: (value) async {
                    await scope.prefs.setBool(
                      NextGenPreferences.reopenKey,
                      value,
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ),
            ),
            if (!isParkedAutomotive && supportsAgentBubbles)
              SettingsItem(
                id: 'ng.chat.agent_bubbles',
                category: SettingsCategory.chat,
                title: (_) => 'Agent bubbles',
                summary: (_) =>
                    'Floating chat bubbles for pinned agents when minimised',
                terms: (_) =>
                    'bubble bubbles floating chat head minimised overlay',
                builder: (_) => const AgentBubblesSettingsCard(),
              ),
            SettingsItem(
              id: 'ng.chat.verbose',
              category: SettingsCategory.chat,
              title: (l) => l.verbose_mode,
              summary: (l) => l.show_tool_calls_thinking_and_message_metadata,
              terms: (l) =>
                  '${l.verbose_mode} ${l.show_tool_calls_thinking_and_message_metadata}',
              builder: (_) =>
                  _VerboseModeSettingsCard(preferences: scope.prefs),
            ),
            SettingsItem(
              id: 'ng.chat.sessionSources',
              category: SettingsCategory.chat,
              title: (l) => l.session_sources,
              terms: (l) =>
                  '${l.session_sources} ${l.telegram_messages} ${l.whatsapp_messages} ${l.discord_chats} ${l.slack_chats} ${l.signal_messages} ${l.command_line_chats} ${l.scheduled_tasks}',
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NgSectionLabel(context.l10n.session_sources),
                  _SessionSourcesFilter(
                    preferences: scope.prefs,
                    connectionId: connectionProfileScopeKey(
                      conn.id,
                      conn.gatewayProfile,
                    ),
                  ),
                ],
              ),
            ),
            if (!isParkedAutomotive)
              SettingsItem(
                id: 'ng.notifications',
                category: SettingsCategory.notifications,
                title: (l) => l.ng_notifications,
                terms: ngPushPreviewTerms,
                // Background work links here: push enrolment (#543).
                targets: [
                  if (!conn.isLocalDevice)
                    SettingsTarget(
                      'ng.notifications.server_push',
                      (l) => l.ng_notify_section_server,
                      const ValueKey('ng-notify-server-push'),
                    ),
                ],
                // The NextGen notification panel lost its mount when settings
                // moved into scoped categories (only Classic registered one).
                builder: (_) => const NgNotificationSettings(),
              ),
            if (AndroidAutoNotifications.available)
              SettingsItem(
                id: 'ng.notifications.androidAuto',
                category: SettingsCategory.notifications,
                title: (l) => l.ng_auto_notifications_title,
                summary: (l) => l.ng_auto_notifications_hint,
                terms: (l) => l.ng_auto_notifications_search_terms,
                builder: (_) => AndroidAutoNotificationsSettingsCard(
                  preferences: scope.prefs,
                ),
              ),
            if (!isParkedAutomotive)
              SettingsItem(
                id: 'voice.gateway',
                category: SettingsCategory.voice,
                title: (l) => l.wake_word_title,
                builder: (_) => NgCard(
                  child: Column(
                    children: [
                      ListenableBuilder(
                        listenable: scope.gateway.voiceLiveMode,
                        builder: (context, _) =>
                            scope.gateway.voiceLiveMode.hasStatus
                            ? VoiceEngineSettingsPanel(
                                controller: scope.gateway.voiceLiveMode,
                              )
                            : const SizedBox.shrink(),
                      ),
                      GatewayWakeSettingsPanel(
                        controller: scope.gateway.wakeWord,
                      ),
                    ],
                  ),
                ),
              ),
            if (!isParkedAutomotive)
              SettingsItem(
                id: 'ng.agent_browser',
                category: SettingsCategory.device,
                title: (l) => l.ng_agent_browser_title,
                summary: (l) => l.ng_agent_browser_settings_subtitle,
                terms: (l) => l.ng_agent_browser_search_terms,
                builder: (_) => const AgentBrowserSettingsCard(),
              ),
            if (!isParkedAutomotive &&
                PhoneUsePlatform.instance.isSupportedPlatform)
              SettingsItem(
                id: 'ng.phone_use',
                category: SettingsCategory.device,
                title: (l) => l.ng_phone_use_title,
                summary: (l) => l.ng_phone_use_settings_subtitle,
                terms: (l) => l.ng_phone_use_search_terms,
                builder: (_) => NgCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: NgRow(
                    key: const ValueKey('ng-settings-phone-use'),
                    icon: Icons.touch_app_rounded,
                    title: ngL.ng_phone_use_title,
                    subtitle: ngL.ng_phone_use_settings_subtitle,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PhoneUseSettingsPage(),
                      ),
                    ),
                  ),
                ),
              ),
            SettingsItem(
              id: 'ng.connection',
              category: SettingsCategory.connections,
              title: (l) => l.ng_saved_gateways,
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NgSectionLabel(ngL.ng_gateway_2),
                  NgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.dns_outlined, color: c.accentText),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    conn.label,
                                    style: NgType.heading.copyWith(
                                      color: c.text,
                                    ),
                                  ),
                                  Text(
                                    scope.gateway.url.display,
                                    style: NgType.caption.copyWith(
                                      color: c.text3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ListenableBuilder(
                              listenable: scope.gateway,
                              builder: (context, _) => NgPill(
                                scope.gateway.state.label,
                                tone: scope.gateway.state.isConnected
                                    ? NgTone.success
                                    : NgTone.warning,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _kv(c, ngL.ng_signed_in, switch (conn) {
                          _ when conn.isLocalDevice =>
                            ngL.ng_local_on_device_loopback,
                          _ when !conn.singleLogin =>
                            ngL.ng_classic_connection_2,
                          _ when conn.usesBrowserSignIn =>
                            _signedInAs == null
                                ? ngL.ng_in_the_browser
                                : ngL.ng_in_the_browser_as(_signedInAs!),
                          _ when conn.signInMethod == 'none' =>
                            ngL.ng_not_required,
                          _ =>
                            _signedInAs ??
                                conn.dashboardUsername ??
                                ngL.ng_password,
                        }),
                        if (supportsServerProfileSwitching(conn))
                          _kv(
                            c,
                            ngL.server_profile_label,
                            conn.gatewayProfile ?? ngL.ng_server_default,
                          )
                        else if (conn.gatewayProfile != null)
                          _kv(c, ngL.ng_profile, conn.gatewayProfile!),
                        if (_report != null) ...[
                          const Divider(height: 24),
                          for (final stage in CheckStage.values)
                            _stage(c, stage, _report!.results[stage]!),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (supportsServerProfileSwitching(conn))
                              TextButton.icon(
                                key: const ValueKey(
                                  'ng-settings-server-profile',
                                ),
                                onPressed: () => _switchServerProfile(scope),
                                icon: const Icon(
                                  Icons.layers_outlined,
                                  size: 18,
                                ),
                                label: Text(ngL.server_profile_switch),
                              ),
                            TextButton.icon(
                              onPressed: _checking ? null : _check,
                              icon: const Icon(Icons.network_check, size: 18),
                              label: Text(
                                _checking
                                    ? ngL.ng_testing
                                    : ngL.ng_test_connection,
                              ),
                            ),
                            if (!conn.isLocalDevice)
                              TextButton.icon(
                                onPressed: scope.signInAgain,
                                icon: const Icon(Icons.login, size: 18),
                                label: Text(ngL.ng_sign_in_again_2),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ...[
                    NgSectionLabel(ngL.ng_saved_gateways),
                    NgCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          for (final other in scope.connections)
                            NgRow(
                              icon: other.id == conn.id
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              title: other.label,
                              subtitle: other.singleLogin
                                  ? (other.singleLoginUrl ?? other.baseUrl)
                                  : ngL.ng_classic_connection(other.baseUrl),
                              trailing: NgGatewayRowTrailing(
                                connection: other,
                                inUse: other.id == conn.id,
                              ),
                              onTap: other.id == conn.id
                                  ? null
                                  : () => scope.switchTo(other.id),
                            ),
                          NgRow(
                            icon: Icons.add,
                            title: ngL.ng_add_a_gateway,
                            onTap: scope.addGateway,
                          ),
                        ],
                      ),
                    ),
                  ],
                  _localHermesSettingsCard(context, scope),
                ],
              ),
            ),
            SettingsItem(
              id: 'ng.chat.historyLine',
              category: SettingsCategory.chat,
              title: (l) => l.ng_history_line,
              terms: (l) =>
                  'history timeline rail ${l.ng_h1tt_timeline_rail_label}',
              builder: (_) => ValueListenableBuilder<NgHistoryLinePosition>(
                valueListenable: nextGenHistoryLinePosition,
                builder: (context, position, _) {
                  String label(NgHistoryLinePosition value) => switch (value) {
                    NgHistoryLinePosition.right => ngL.ng_history_line_right,
                    NgHistoryLinePosition.left => ngL.ng_history_line_left,
                    NgHistoryLinePosition.off => ngL.ng_off,
                  };
                  return Card(
                    child: ListTile(
                      key: const ValueKey('ng-history-line-setting'),
                      title: Text(ngL.ng_history_line),
                      subtitle: Text(label(position)),
                      trailing: PopupMenuButton<NgHistoryLinePosition>(
                        key: const ValueKey('ng-history-line-menu'),
                        tooltip: ngL.ng_history_line,
                        initialValue: position,
                        icon: const Icon(Icons.swap_horiz),
                        onSelected: (value) =>
                            NextGenPreferences.setHistoryLinePosition(
                              scope.prefs,
                              value,
                            ),
                        itemBuilder: (_) => [
                          for (final value in NgHistoryLinePosition.values)
                            CheckedPopupMenuItem(
                              value: value,
                              checked: value == position,
                              child: Text(label(value)),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // Last in Chat & sessions so the settings above keep their places.
            SettingsItem(
              id: 'ng.chat.sidebarShortcuts',
              category: SettingsCategory.chat,
              title: (l) => l.ng_sidebar_shortcuts_title,
              summary: (l) => l.ng_sidebar_shortcuts_subtitle,
              terms: (l) =>
                  '${l.ng_sidebar_shortcuts_title} ${l.ng_more_kanban} ${l.ng_agents} ${l.ng_scheduled} ${l.ng_insights}',
              builder: (_) => NgSidebarShortcutsSetting(
                prefs: scope.prefs,
                parkedAutomotive: isParkedAutomotive,
              ),
            ),
            // After Sidebar shortcuts: also last, for the same reason.
            ngSidebarAttentionFirstSettingsItem(scope.prefs),
            if (!conn.isLocalDevice)
              SettingsItem(
                id: 'ng.tailscale',
                category: SettingsCategory.connections,
                title: (l) => l.tailnet_title,
                summary: (l) => tailnetAvailable
                    ? l.tailnet_subtitle
                    : l.tailnet_unavailable,
                showSummaryInSearch: true,
                terms: (l) =>
                    'Tailscale tailnet VPN ${l.tailnet_title} ${l.tailnet_subtitle}',
                builder: (_) => canManageTailnet
                    ? NgCard(
                        key: const ValueKey('ng-settings-tailnet-card'),
                        child: TailnetConnectionCard(
                          key: ValueKey('ng-settings-tailnet-${conn.id}'),
                          connection: conn,
                          connectionManager: scope.connManager,
                          onConnectionChanged: (_) => unawaited(scope.reload()),
                        ),
                      )
                    : NgCard(
                        key: const ValueKey('ng-settings-tailnet-unavailable'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ngL.tailnet_title,
                              style: NgType.heading.copyWith(color: c.text),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              ngL.tailnet_unavailable,
                              style: NgType.body.copyWith(color: c.text2),
                            ),
                          ],
                        ),
                      ),
              ),
            // The device account is a normal Hermes dashboard on loopback:
            // model and provider management apply to it as well.
            SettingsItem(
              id: 'models',
              category: SettingsCategory.connections,
              title: (l) => l.ng_model_management,
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NgSectionLabel(ngL.ng_models_and_providers),
                  NgCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: NgRow(
                      key: const ValueKey('ng-settings-model-management'),
                      icon: Icons.tune,
                      title: ngL.ng_model_management,
                      subtitle: ngL.ng_default_fallback_and_auxiliary_models,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NgModelsPage(
                            connection: conn,
                            client: scope.gateway.dashboard,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SettingsItem(
              id: 'ng.models.picker',
              category: SettingsCategory.connections,
              title: (l) => l.model_picker_settings_title,
              terms: (l) => l.model_picker_settings_subtitle,
              builder: (_) => NgCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: NgRow(
                  key: const ValueKey('ng-settings-model-picker'),
                  icon: Icons.visibility_outlined,
                  title: ngL.model_picker_settings_title,
                  subtitle: ngL.model_picker_settings_subtitle,
                  // Discovery starts only when the page opens, never here.
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ModelPickerSettingsScreen(
                        connection: conn,
                        preferences: scope.prefs,
                        dashboardClient: scope.gateway.dashboard,
                        nextGen: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SettingsItem(
              id: 'ng.connection.sign-out',
              category: SettingsCategory.security,
              title: (l) => l.ng_sign_out,
              builder: (_) => NgCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ngL.settings_danger,
                      style: NgType.heading.copyWith(color: c.danger),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: c.danger),
                      onPressed: () => _signOut(conn),
                      icon: const Icon(Icons.logout),
                      label: Text(ngL.ng_sign_out_of(conn.label)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _signOut(SavedConnection conn) async {
    final generation = _generation;
    final scope = NgScope.of(context);
    final ok = await ngConfirm(
      context,
      title: ngL.ng_sign_out_of(conn.label),
      body: (isDesktopOs
          ? ngL.ng_this_gateway_and_its_saved_sign_desktop(desktopDeviceName)
          : ngL.ng_this_gateway_and_its_saved_sign),
      confirm: ngL.ng_sign_out,
    );
    if (!ok || !mounted || generation != _generation) return;
    await scope.signOut(conn);
  }

  Future<void> _switchServerProfile(NgScope scope) async {
    final generation = _generation;
    final gateway = scope.gateway;
    final selection = await showServerProfileSheet(
      context,
      connection: scope.connection,
      dashboard: gateway.dashboard,
      loadProfiles: scope.testProfileLoader,
      useNextGenTheme: true,
    );
    if (selection == null || !mounted || generation != _generation) return;
    if (!identical(NgScope.of(context).gateway, gateway)) return;
    try {
      await scope.switchServerProfile?.call(selection.profile);
    } catch (_) {
      if (mounted) ngToast(context, ngL.server_profile_save_failed);
    }
  }

  Widget _localHermesSettingsCard(BuildContext context, NgScope scope) {
    final localCtrl = scope.localRuntime ?? LocalRuntimeController.instance;
    final background =
        widget.localBackground ?? LocalCloudBackgroundController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([localCtrl, background]),
      builder: (context, _) {
        if (!localCtrl.isSupported) return const SizedBox.shrink();
        final isDesktop = localCtrl.capabilities.desktopHost;
        final textOnly = localCtrl.capabilities.basicChatTextOnly;
        final desktopVersion = localCtrl.desktopService?.snapshot.version;
        final statusText = isDesktop
            ? (localCtrl.isRunning
                  ? ngL.ng_desktop_local_running_on_port(
                      '${localCtrl.livePort}',
                    )
                  : localCtrl.isModelInstalled
                  ? (desktopVersion != null
                        ? ngL.ng_desktop_local_installed_version(desktopVersion)
                        : ngL.ng_desktop_local_installed_unknown)
                  : ngL.ng_desktop_local_run_subtitle)
            : localCtrl.isRunning
            ? ngL.ng_local_running_status
            : localCtrl.isModelInstalled
            ? ngL.ng_local_model_ready
            : textOnly
            ? ngL.ng_local_run_on_device_subtitle
            : ngL.ng_local_full_subtitle;
        final device = scope.connection.isLocalDevice
            ? scope.connection
            : scope.connections.where((c) => c.isLocalDevice).firstOrNull;
        final c = NgColors.of(context);
        final issue = switch (background.issue) {
          LocalBackgroundIssue.permissionDenied =>
            ngL.ng_local_background_permission_denied,
          LocalBackgroundIssue.unavailable =>
            ngL.ng_local_background_unavailable,
          LocalBackgroundIssue.failed => ngL.ng_local_background_failed,
          null => null,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NgSectionLabel(ngL.ng_local_title),
            NgCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  NgRow(
                    key: const ValueKey('ng-settings-local-hermes'),
                    icon: isDesktop
                        ? Icons.computer_rounded
                        : Icons.phone_android_rounded,
                    title: ngL.ng_local_title,
                    subtitle: statusText,
                    trailing: NgPill(
                      localCtrl.isRunning
                          ? ngL.ng_running
                          : isDesktop
                          ? ngL.ng_desktop_local_badge_computer
                          : textOnly
                          ? ngL.ng_local_experimental_badge
                          : ngL.ng_local_badge_on_device,
                      tone: localCtrl.isRunning
                          ? NgTone.success
                          : isDesktop
                          ? NgTone.neutral
                          : textOnly
                          ? NgTone.warning
                          : NgTone.neutral,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => NgLocalRuntimeScreen(
                          connManager: scope.connManager,
                          controller: localCtrl,
                          onConnected: (saved) async {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                            await scope.useLocalConnection?.call(saved);
                          },
                        ),
                      ),
                    ),
                  ),
                  if (device != null)
                    NgRow(
                      key: const ValueKey('ng-settings-local-cloud-providers'),
                      icon: Icons.cloud_outlined,
                      title: ngL.ng_cloud_providers,
                      subtitle: ngL.ng_cloud_providers_subtitle,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NgCloudProvidersPage(
                            connection: device,
                            // The active device account's own client; any
                            // other account gets a page-owned loopback client.
                            client: identical(device, scope.connection)
                                ? scope.gateway.dashboard
                                : null,
                          ),
                        ),
                      ),
                    ),
                  if (!isDesktop)
                    Padding(
                      key: const ValueKey('ng-settings-local-background'),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2, right: 12),
                            child: Icon(
                              Icons.notifications_active_outlined,
                              size: 20,
                              color: c.text2,
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ngL.ng_local_background_title,
                                  style: NgType.label.copyWith(color: c.text),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ngL.ng_local_background_subtitle,
                                  style: NgType.caption.copyWith(
                                    color: c.text3,
                                  ),
                                ),
                                if (issue != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    issue,
                                    key: const ValueKey(
                                      'ng-settings-local-background-issue',
                                    ),
                                    style: NgType.caption.copyWith(
                                      color: c.warning,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch(
                            key: const ValueKey(
                              'ng-settings-local-background-switch',
                            ),
                            value: background.enabled,
                            onChanged: background.busy
                                ? null
                                : (value) =>
                                      unawaited(background.setEnabled(value)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _kv(NgColors c, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: NgType.label.copyWith(color: c.text3)),
        const SizedBox(height: 4),
        Text(v, style: NgType.label.copyWith(color: c.text)),
      ],
    ),
  );

  Widget _stage(NgColors c, CheckStage stage, StageResult r) {
    final (icon, color) = switch (r.outcome) {
      CheckOutcome.passed => (Icons.check_circle, c.success),
      CheckOutcome.failed => (Icons.cancel, c.danger),
      CheckOutcome.checking => (Icons.more_horiz, c.accent),
      CheckOutcome.skipped => (Icons.remove_circle_outline, c.text3),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stage.label, style: NgType.label.copyWith(color: c.text)),
                Text(r.detail, style: NgType.caption.copyWith(color: c.text2)),
                if (r.fix != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      r.fix!,
                      style: NgType.caption.copyWith(color: c.accentText),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VerboseModeSettingsCard extends StatefulWidget {
  const _VerboseModeSettingsCard({required this.preferences});

  final SharedPreferences preferences;

  @override
  State<_VerboseModeSettingsCard> createState() =>
      _VerboseModeSettingsCardState();
}

class _VerboseModeSettingsCardState extends State<_VerboseModeSettingsCard> {
  @override
  void initState() {
    super.initState();
    VerboseModePreferenceStore.read(widget.preferences);
  }

  @override
  void didUpdateWidget(covariant _VerboseModeSettingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.preferences, widget.preferences)) {
      VerboseModePreferenceStore.read(widget.preferences);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: verboseModeEnabled,
      builder: (context, verbose, _) => Card(
        child: SwitchListTile(
          key: const ValueKey('ng-settings-verbose-mode'),
          title: Text(context.l10n.verbose_mode),
          subtitle: Text(
            context.l10n.show_tool_calls_thinking_and_message_metadata,
          ),
          secondary: const Icon(Icons.terminal),
          value: verbose,
          onChanged: (value) => VerboseModePreferenceStore.setEnabled(
            value,
            prefs: widget.preferences,
          ),
        ),
      ),
    );
  }
}

class _SessionSourcesFilter extends StatefulWidget {
  const _SessionSourcesFilter({
    required this.preferences,
    required this.connectionId,
  });

  final SharedPreferences preferences;
  final String connectionId;

  @override
  State<_SessionSourcesFilter> createState() => _SessionSourcesFilterState();
}

class _SessionSourcesFilterState extends State<_SessionSourcesFilter> {
  Map<String, String> get _knownSources => {
    'acp': context.l10n.autonomous_agents,
    'api_server': context.l10n.external_api_clients,
    'cli': context.l10n.command_line_chats,
    'cron': context.l10n.scheduled_tasks,
    'desktop': context.l10n.desktop_app,
    'discord': context.l10n.discord_chats,
    'gateway': context.l10n.gateway_api_access,
    'mobile': context.l10n.phone_or_tablet,
    'signal': context.l10n.signal_messages,
    'slack': context.l10n.slack_chats,
    'telegram': context.l10n.telegram_messages,
    'tool': context.l10n.developer_tool_calls,
    'tui': context.l10n.terminal_sessions,
    'whatsapp': context.l10n.whatsapp_messages,
  };

  late Set<String> _excluded;

  @override
  void initState() {
    super.initState();
    _load();
    sessionSourceFilterChanges.addListener(_sync);
  }

  @override
  void didUpdateWidget(covariant _SessionSourcesFilter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.connectionId != widget.connectionId ||
        !identical(oldWidget.preferences, widget.preferences)) {
      _load();
    }
  }

  @override
  void dispose() {
    sessionSourceFilterChanges.removeListener(_sync);
    super.dispose();
  }

  void _load() {
    _excluded = readExcludedSessionSources(
      widget.preferences,
      widget.connectionId,
    ).toSet();
  }

  void _sync() {
    if (!mounted) return;
    setState(_load);
  }

  Future<void> _toggle(String source, bool enabled) async {
    setState(() {
      if (enabled) {
        _excluded.remove(source);
      } else {
        _excluded.add(source);
      }
    });
    await saveExcludedSessionSources(
      widget.preferences,
      widget.connectionId,
      _excluded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _knownSources.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return Card(
      key: const ValueKey('ng-settings-session-sources'),
      child: Column(
        children: [
          for (final entry in entries)
            CheckboxListTile(
              key: ValueKey('ng-session-source-${entry.key}'),
              dense: true,
              title: Text(entry.value),
              value: !_excluded.contains(entry.key),
              onChanged: (checked) => _toggle(entry.key, checked ?? true),
            ),
        ],
      ),
    );
  }
}

/// Kyllene's notification settings: replies and requests while the app is
/// out of sight, and keeping a running reply connected in the background.
class NgNotificationSettings extends StatelessWidget {
  const NgNotificationSettings({super.key});

  static const _replyKinds = [
    HermesNotificationKind.turnDone,
    HermesNotificationKind.turnError,
  ];
  static const _requestKinds = [
    HermesNotificationKind.approval,
    HermesNotificationKind.input,
  ];
  static const _jobKinds = [HermesNotificationKind.backgroundDone];

  /// One inset for every row so titles share a left edge: the card supplies
  /// the 16 px gutter, rows add none, and no row carries a leading icon.
  static const _row = EdgeInsets.zero;

  Future<void> _setKinds(List<HermesNotificationKind> kinds, bool on) async {
    for (final k in kinds) {
      await NotificationPrefsStore.setKind(k, on);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final scope = NgScope.of(context);
    return ListenableBuilder(
      listenable: notificationPrefs,
      builder: (context, _) {
        final prefs = notificationPrefs.value;
        final on = prefs.enabled;
        bool all(List<HermesNotificationKind> kinds) =>
            kinds.every((k) => prefs.kinds[k] == true);
        Widget kindSwitch(
          String key,
          String title,
          String subtitle,
          List<HermesNotificationKind> kinds,
        ) => SwitchListTile(
          key: ValueKey(key),
          contentPadding: _row,
          title: Text(title),
          subtitle: Text(subtitle),
          value: on && all(kinds),
          onChanged: on ? (v) => _setKinds(kinds, v) : null,
        );
        return Column(
          key: const ValueKey('ng-notification-settings'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NgSectionLabel(ngL.ng_notify_section_device),
            NgCard(
              key: const ValueKey('ng-notify-device-card'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    key: const ValueKey('ng-notify-enabled'),
                    contentPadding: _row,
                    title: Text(ngL.ng_notifications),
                    subtitle: Text(ngL.ng_notifications_hint),
                    value: on,
                    onChanged: (v) async {
                      await NotificationPrefsStore.setEnabled(v);
                      if (v) {
                        await TurnNotificationService.shared.ensureInitialized(
                          requestPermission: true,
                        );
                      }
                    },
                  ),
                  kindSwitch(
                    'ng-notify-replies',
                    ngL.ng_notify_replies,
                    ngL.ng_notify_replies_hint,
                    _replyKinds,
                  ),
                  kindSwitch(
                    'ng-notify-requests',
                    ngL.ng_notify_requests,
                    ngL.ng_notify_requests_hint,
                    _requestKinds,
                  ),
                  kindSwitch(
                    'ng-notify-jobs',
                    ngL.background_task_completed,
                    ngL.background_task_completed_description,
                    _jobKinds,
                  ),
                  SwitchListTile(
                    key: const ValueKey('ng-notify-free-models-new'),
                    contentPadding: _row,
                    title: Text(ngL.ng_free_models_notify_new_title),
                    subtitle: Text(ngL.ng_free_models_notify_new_hint),
                    value:
                        on &&
                        prefs.kindEnabled(HermesNotificationKind.newFreeModels),
                    onChanged: on
                        ? (v) => unawaited(
                            FreeModelsMonitorRegistry.resolve(
                              context,
                            ).setNotificationKindEnabled(
                              HermesNotificationKind.newFreeModels,
                              v,
                            ),
                          )
                        : null,
                  ),
                  SwitchListTile(
                    key: const ValueKey('ng-notify-free-models-unavailable'),
                    contentPadding: _row,
                    title: Text(ngL.ng_free_models_notify_unavailable_title),
                    subtitle: Text(ngL.ng_free_models_notify_unavailable_hint),
                    value:
                        on &&
                        prefs.kindEnabled(
                          HermesNotificationKind.assignedFreeModelUnavailable,
                        ),
                    onChanged: on
                        ? (v) => unawaited(
                            FreeModelsMonitorRegistry.resolve(
                              context,
                            ).setNotificationKindEnabled(
                              HermesNotificationKind
                                  .assignedFreeModelUnavailable,
                              v,
                            ),
                          )
                        : null,
                  ),
                  if (!isParkedAutomotive)
                    ListTile(
                      key: const ValueKey('ng-open-free-models'),
                      contentPadding: _row,
                      title: Text(ngL.ng_free_models_open_monitor),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => unawaited(openFreeModelsPage(context)),
                    ),
                  CompletionSoundSettings(
                    prefs: prefs,
                    contentPadding: _row,
                    showActivityShare: false,
                  ),
                  ListTile(
                    key: const ValueKey('ng-send-test-notification'),
                    contentPadding: _row,
                    title: Text(ngL.ng_send_test_notification),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final ok = await TurnNotificationService.shared
                          .sendTestNotification(
                            title: ngL.ng_test_notification_title,
                            body: ngL.ng_test_notification_body,
                          );
                      if (context.mounted) {
                        ngToast(
                          context,
                          ok
                              ? ngL.ng_test_notification_sent
                              : isWindowsPlatform
                              ? ngL.windows_notifications_blocked
                              : ngL.ng_notifications_blocked,
                        );
                      }
                    },
                  ),
                  ListTile(
                    key: const ValueKey('ng-recent-notifications'),
                    contentPadding: _row,
                    title: Text(ngL.ng_recent_notifications),
                    subtitle: Text(
                      isWindowsPlatform
                          ? ngL.windows_notification_diagnostics
                          : ngL.ng_recent_notifications_hint,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      unawaited(TurnNotificationService.loadRecentAttempts());
                      showNgSheet<void>(
                        context,
                        builder: (_) => const NgRecentNotificationsSheet(),
                      );
                    },
                  ),
                  if (!on)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        ngL.ng_notifications_off_hint,
                        style: NgType.caption.copyWith(color: c.text3),
                      ),
                    ),
                ],
              ),
            ),
            // Server push via Nous's connector plugin and the Ares relay. Not
            // for the on-device loopback: there is no second device to push to.
            if (!scope.connection.isLocalDevice) ...[
              NgSectionLabel(
                ngL.ng_notify_section_server,
                key: const ValueKey('ng-notify-server-push'),
              ),
              // The connector's push relay is Android-only (ConnectorPush
              // returns early elsewhere), so other platforms show only the
              // activity share, which any gateway notification plugin reads.
              if (defaultTargetPlatform == TargetPlatform.android) ...[
                NgMobileConnectorCard(
                  dashboard: scope.gateway.dashboard,
                  connectionId: scope.connection.id,
                  profile: scope.connection.gatewayProfile,
                ),
                const SizedBox(height: 10),
                NgPushPreviewSettings(connectionId: scope.connection.id),
                const SizedBox(height: 10),
              ],
              NgCard(
                key: const ValueKey('ng-notify-server-card'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: SwitchListTile(
                  key: const ValueKey('share-chat-activity'),
                  contentPadding: _row,
                  title: Text(ngL.chat_activity_share),
                  subtitle: Text(ngL.chat_activity_share_hint),
                  value: prefs.shareWindowActivity,
                  onChanged: NotificationPrefsStore.setShareWindowActivity,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// What Ares tried to post lately and what came of it, so a notification
/// that never showed can be explained on the device. Earlier runs' entries
/// keep only kind, id, outcome and error class.
class NgRecentNotificationsSheet extends StatelessWidget {
  const NgRecentNotificationsSheet({super.key});

  static String _detail(String detail) =>
      TurnNotificationService.localizedAttemptDetail(ngL, detail);

  @override
  Widget build(BuildContext context) {
    final c = NgColors.of(context);
    final service = TurnNotificationService.shared;
    return SafeArea(
      child: ValueListenableBuilder<List<NotificationAttempt>>(
        valueListenable: TurnNotificationService.recentAttempts,
        builder: (context, attempts, _) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Text(
                ngL.ng_recent_notifications,
                style: NgType.heading.copyWith(color: c.text),
              ),
              const SizedBox(height: 6),
              Text(
                [
                  service.permissionGranted
                      ? ngL.ng_notify_permission_granted
                      : ngL.ng_notify_permission_denied,
                  notificationPrefs.value.enabled
                      ? ngL.ng_notify_master_on
                      : ngL.ng_notify_master_off,
                ].join(' · '),
                style: NgType.bodySmall.copyWith(color: c.text2),
              ),
              const SizedBox(height: 12),
              if (attempts.isEmpty)
                Text(
                  ngL.ng_recent_notifications_empty,
                  style: NgType.bodySmall.copyWith(color: c.text3),
                ),
              for (final a in attempts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        a.succeeded
                            ? Icons.check_circle_outline
                            : switch (a.outcome) {
                                'skipped' => Icons.remove_circle_outline,
                                'unknown' => Icons.help_outline,
                                _ => Icons.error_outline,
                              },
                        size: 18,
                        color: a.succeeded
                            ? c.success
                            : switch (a.outcome) {
                                'skipped' => c.text3,
                                'unknown' => c.text2,
                                _ => c.danger,
                              },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${ngStamp(context, a.at, seconds: true)} · ${a.kind} · ${a.outcome}',
                              style: NgType.caption.copyWith(color: c.text3),
                            ),
                            if (a.title.isNotEmpty)
                              Text(
                                a.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.bodySmall.copyWith(color: c.text),
                              ),
                            if (a.reference.isNotEmpty)
                              Text(
                                a.reference,
                                style: NgType.caption.copyWith(color: c.text2),
                              ),
                            if (a.detail != null)
                              Text(
                                _detail(a.detail!),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: NgType.caption.copyWith(
                                  color: a.outcome == 'failed'
                                      ? c.danger
                                      : c.text2,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
