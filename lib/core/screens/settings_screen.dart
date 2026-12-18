// Device settings, appearance, connection information and app info.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../free_models/free_models_entry.dart';
import '../parked_automotive.dart';
import '../settings/settings_browser.dart';
import 'model_picker_settings_screen.dart';
import '../services/app_licenses.dart';
import '../utils/platform_capabilities.dart';
import '../widgets/completion_sound_settings.dart';
import '../widgets/recent_notifications_sheet.dart';
import '../services/locale_preference.dart';
import '../services/prompt_cache_ui_preference.dart';
import 'provider_oauth_screen.dart';
import '../services/config_backup_io.dart';
import '../services/config_backup_service.dart';
import '../services/connection_manager.dart';
import '../services/auto_speak_replies.dart';
import '../services/barge_in_preference.dart';
import '../services/notification_prefs.dart';
import '../widgets/background_work_settings.dart';
import '../services/turn_notification_service.dart';
import '../widgets/config_backup_card.dart';
import '../widgets/mobile_push_settings.dart';
import '../widgets/text_size_settings_card.dart';
import '../widgets/keep_awake_settings_card.dart';
import '../widgets/desktop_shortcuts.dart' show desktopShortcutsAvailable;
import '../widgets/keyboard_shortcuts_settings_card.dart';
import '../theme/hermes_theme.dart';
import '../presentation/presentation_settings.dart';
import '../../main.dart';
import '../../nextgen/nextgen_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../services/legal_links.dart';
import '../desktop/desktop_integration_card.dart';
import '../desktop/desktop_os.dart';

import 'package:hermes_android/core/l10n/l10n.dart';
import '../widgets/read_aloud_settings_card.dart';

class SettingsScreen extends StatefulWidget {
  final SavedConnection connection;
  final DashboardClient? dashboardClient;
  final ConnectionManager? connectionManager;
  final List<SettingsItem> extraItems;
  final Widget Function(List<SettingsItem>)? catalogueBuilder;
  final SettingsCategory? initialCategory;
  final String? initialTarget;
  const SettingsScreen({
    required this.connection,
    this.dashboardClient,
    this.connectionManager,
    this.extraItems = const [],
    this.catalogueBuilder,
    this.initialCategory,
    this.initialTarget,
    super.key,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  ConnectionManager get _manager =>
      widget.connectionManager ??
      context.findAncestorStateOfType<HermesAppState>()!.widget.connManager;

  @override
  Widget build(BuildContext context) {
    final prefs = _manager.prefs;
    final app = context.findAncestorStateOfType<HermesAppState>();
    final extraIds = {for (final item in widget.extraItems) item.id};
    Widget browse({required List<SettingsItem> items}) =>
        widget.catalogueBuilder?.call(items) ??
        SettingsBrowser(
          key: ValueKey((
            widget.connection.id,
            widget.connection.gatewayProfile,
            widget.connection.baseUrl,
            widget.dashboardClient,
          )),
          initialCategory: widget.initialCategory,
          initialTarget: widget.initialTarget,
          items: items,
        );
    return browse(
      items: [
        ...widget.extraItems.where(
          (item) => item.id != 'ng.connection.sign-out',
        ),
        SettingsItem(
          id: 'language',
          category: SettingsCategory.general,
          title: (l) => l.app_language,
          summary: (l) =>
              '${l.app_language}: ${LocalePreference.read(prefs) == null ? l.app_language_system : LocalePreference.name(LocalePreference.read(prefs)!)}',
          builder: (context) => Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<String>(
                key: ValueKey(
                  'app-language-${LocalePreference.read(prefs)?.toLanguageTag() ?? 'system'}',
                ),
                initialValue:
                    LocalePreference.read(prefs)?.toLanguageTag() ?? 'system',
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.l10n.app_language,
                  prefixIcon: const Icon(Icons.language),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'system',
                    child: Text(context.l10n.app_language_system),
                  ),
                  for (final locale in preferredSupportedLocales())
                    DropdownMenuItem(
                      value: locale.toLanguageTag(),
                      child: Text(LocalePreference.name(locale)),
                    ),
                ],
                onChanged: (tag) async {
                  final locale = tag == 'system'
                      ? null
                      : preferredSupportedLocales().firstWhere(
                          (l) => l.toLanguageTag() == tag,
                        );
                  if (app != null) {
                    await app.setLocale(locale);
                  } else {
                    await LocalePreference.save(prefs, locale);
                  }
                  if (mounted) setState(() {});
                },
              ),
            ),
          ),
        ),
        SettingsItem(
          id: 'text-size',
          category: SettingsCategory.appearance,
          title: (l) => l.text_size,
          builder: (_) => TextSizeSettingsCard(
            preferences: prefs,
            onChanged: (preference) => app?.setTextSizePreference(preference),
          ),
        ),
        SettingsItem(
          id: 'asks-you-highlight',
          category: SettingsCategory.appearance,
          title: (l) => l.ng_asks_you_highlight,
          summary: (l) => l.ng_asks_you_highlight_summary,
          builder: (_) => ValueListenableBuilder<bool>(
            valueListenable: asksYouHighlightEnabled,
            builder: (context, enabled, _) => Card(
              child: SwitchListTile(
                key: const ValueKey('asks-you-highlight-setting'),
                title: Text(context.sharedL10n.ng_asks_you_highlight),
                subtitle: Text(
                  context.sharedL10n.ng_asks_you_highlight_summary,
                ),
                value: enabled,
                onChanged: (value) =>
                    NextGenPreferences.setAsksYouHighlight(prefs, value),
              ),
            ),
          ),
        ),
        SettingsItem(
          id: 'presentation',
          category: SettingsCategory.appearance,
          title: (l) => l.appearance_imported_themes,
          targets: [
            SettingsTarget(
              'presentation.font.chat',
              (l) => l.appearance_chat_font,
              const ValueKey('presentation-chat-font'),
            ),
            SettingsTarget(
              'presentation.font.terminal',
              (l) => l.appearance_terminal_font,
              const ValueKey('presentation-terminal-font'),
            ),
            SettingsTarget(
              'presentation.direction',
              (l) => l.appearance_tour_direction_title,
              const ValueKey('presentation-direction'),
            ),
            SettingsTarget(
              'presentation.bubble',
              (l) => l.appearance_user_bubble_opacity,
              const ValueKey('presentation-bubble-opacity'),
            ),
            SettingsTarget(
              'presentation.embeds',
              (l) => l.appearance_inline_embeds,
              const ValueKey('presentation-embeds'),
            ),
            SettingsTarget(
              'presentation.reactions',
              (l) => l.appearance_emoji_reactions,
              const ValueKey('presentation-reactions'),
            ),
            SettingsTarget(
              'presentation.hearts',
              (l) => l.appearance_celebration_hearts,
              const ValueKey('presentation-hearts'),
            ),
            SettingsTarget(
              'presentation.pet.enabled',
              (l) => l.appearance_pet_companion,
              const ValueKey('presentation-pet-enabled'),
            ),
            SettingsTarget(
              'presentation.radio.enabled',
              (l) => l.appearance_radio,
              const ValueKey('presentation-radio-enabled'),
            ),
            SettingsTarget(
              'presentation.tour',
              (l) => l.appearance_replay_tour,
              const ValueKey('presentation-replay-tour'),
            ),
          ],
          terms: (l) =>
              '${l.appearance_chat_font} ${l.appearance_terminal_font} ${l.appearance_tour_direction_title} ${l.appearance_inline_embeds} ${l.appearance_pet_companion} ${l.appearance_radio} ${l.appearance_replay_tour}',
          builder: (_) => PresentationSettingsPanel(preferences: prefs),
        ),
        SettingsItem(
          id: 'chat.prompt_cache_status',
          category: SettingsCategory.chat,
          title: (l) => l.ng_cacheui_setting_status_title,
          summary: (l) => l.ng_cacheui_setting_status_title,
          terms: (l) =>
              '${l.ng_cacheui_setting_status_title} '
              '${l.ng_cacheui_setting_status_subtitle} '
              '${l.ng_cacheui_setting_animate_title} '
              '${l.ng_cacheui_setting_animate_subtitle}',
          targets: [
            SettingsTarget(
              'chat.prompt_cache_status.show',
              (l) => l.ng_cacheui_setting_status_title,
              const ValueKey('settings-prompt-cache-status-switch'),
            ),
            SettingsTarget(
              'chat.prompt_cache_status.animate',
              (l) => l.ng_cacheui_setting_animate_title,
              const ValueKey('settings-prompt-cache-animation-switch'),
            ),
          ],
          builder: (_) => _PromptCacheSettingsCard(preferences: prefs),
        ),
        if (!isParkedAutomotive) ...[
          SettingsItem(
            id: 'voice.reply',
            category: SettingsCategory.voice,
            title: (l) => l.voice,
            builder: (_) => _VoicePicker(),
          ),
          SettingsItem(
            id: 'voice.auto-read',
            category: SettingsCategory.voice,
            title: (l) => l.auto_speak_replies_title,
            builder: (_) => const _AutoSpeakToggle(),
          ),
          SettingsItem(
            id: 'voice.barge-in',
            category: SettingsCategory.voice,
            title: (l) => l.barge_in_title,
            builder: (_) => const _BargeInToggle(),
          ),
          SettingsItem(
            id: 'voice.read-aloud',
            category: SettingsCategory.voice,
            title: (l) => l.ng_voice_stream_segments_title,
            summary: (l) => l.ng_voice_stream_segments_subtitle,
            terms: (l) =>
                '${l.ng_voice_stream_segments_title} '
                '${l.ng_voice_stream_segments_subtitle} ${l.ng_read_aloud} '
                '${l.ng_voice_highlight_title} ${l.ng_voice_highlight_subtitle}',
            targets: [
              SettingsTarget(
                'voice.read-aloud.segments',
                (l) => l.ng_voice_stream_segments_title,
                ReadAloudSettingsCard.segmentsSwitchKey,
              ),
              SettingsTarget(
                'voice.read-aloud.highlight',
                (l) => l.ng_voice_highlight_title,
                ReadAloudSettingsCard.highlightSwitchKey,
              ),
            ],
            builder: (_) => const ReadAloudSettingsCard(),
          ),
        ],
        if (!isParkedAutomotive &&
            (supportsLocalNotifications || isWindowsPlatform) &&
            // NextGen supplies its own consolidated notifications page.
            !extraIds.contains('ng.notifications'))
          SettingsItem(
            id: 'notifications',
            category: SettingsCategory.notifications,
            title: (l) => l.enable_notifications,
            targets: [
              SettingsTarget(
                'notifications.sound',
                (l) => l.completion_sound,
                const ValueKey('completion-sound'),
              ),
              SettingsTarget(
                'notifications.activity',
                (l) => l.chat_activity_share,
                const ValueKey('share-chat-activity'),
              ),
              SettingsTarget(
                'notifications.mute',
                (l) => l.app_sounds_mute,
                const ValueKey('mute-app-sounds'),
              ),
              SettingsTarget(
                'notifications.test',
                (l) => l.send_test_notification,
                const ValueKey('notifications-test'),
              ),
              SettingsTarget(
                'notifications.recent',
                (l) => l.ng_recent_notifications,
                const ValueKey('classic-recent-notifications'),
              ),
              for (final kind in HermesNotificationKind.values)
                SettingsTarget(
                  'notifications.${kind.name}',
                  (l) => _NotificationSettingsState.kindLabel(l, kind),
                  ValueKey('notifications-${kind.name}'),
                ),
            ],
            terms: (l) =>
                '${l.completion_sound} ${l.app_sounds_mute} ${l.chat_activity_share} ${l.send_test_notification} ${l.ng_recent_notifications}',
            builder: (_) => const _NotificationSettings(),
          ),
        if (supportsAndroidBackgroundWork) ...[
          if (supportsEmbeddedMobilePush &&
              !isParkedAutomotive &&
              // Classic UnifiedPush hints; NextGen uses the connector relay.
              !extraIds.contains('ng.notifications'))
            SettingsItem(
              id: 'notifications.push',
              category: SettingsCategory.notifications,
              title: (l) => l.rel_svc_push_background_notifications,
              builder: (_) => MobilePushSettings(
                connection: widget.connection,
                connectionManager: _manager,
              ),
            ),
          SettingsItem(
            id: 'background',
            category: SettingsCategory.device,
            title: (l) => l.background_work,
            // The shortcut opens the push enrolment that exists here (#543).
            builder: (_) => BackgroundWorkSettings(
              pushSettings: isParkedAutomotive || !supportsEmbeddedMobilePush
                  ? null
                  : extraIds.contains('ng.notifications')
                  ? widget.connection.isLocalDevice
                        ? null
                        : BackgroundPushSettings.connector
                  : BackgroundPushSettings.classic,
            ),
          ),
        ],
        SettingsItem(
          id: 'device.keep-awake',
          category: SettingsCategory.device,
          title: (l) =>
              isDesktopOs ? l.keep_awake_title : l.keep_awake_title_mobile,
          builder: (_) => KeepAwakeSettingsCard(preferences: prefs),
        ),
        if (isDesktopOs)
          SettingsItem(
            id: 'desktop',
            category: SettingsCategory.device,
            title: (l) => l.desktop_integration_title,
            builder: (_) => DesktopIntegrationCard(preferences: prefs),
          ),
        if (desktopShortcutsAvailable())
          SettingsItem(
            id: 'shortcuts',
            category: SettingsCategory.device,
            title: (l) => l.keyboard_shortcuts_title,
            builder: (_) => KeyboardShortcutsSettingsCard(preferences: prefs),
          ),
        if (!extraIds.contains('ng.connection'))
          SettingsItem(
            id: 'connection.info',
            category: SettingsCategory.connections,
            title: (l) => l.connection_section,
            summary: (_) => widget.connection.label,
            builder: (context) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow(context.l10n.label, widget.connection.label),
                    _infoRow(context.l10n.host, widget.connection.host),
                    _infoRow(context.l10n.port, '${widget.connection.port}'),
                    _infoRow(context.l10n.base_url, widget.connection.baseUrl),
                  ],
                ),
              ),
            ),
          ),
        if (!extraIds.contains('ng.models.picker'))
          SettingsItem(
            id: 'models.picker',
            category: SettingsCategory.connections,
            title: (l) => l.model_picker_settings_title,
            terms: (l) => l.model_picker_settings_subtitle,
            builder: (context) => Card(
              child: ListTile(
                key: const ValueKey('model-picker-settings'),
                leading: const Icon(Icons.visibility_outlined),
                title: Text(context.l10n.model_picker_settings_title),
                subtitle: Text(context.l10n.model_picker_settings_subtitle),
                trailing: const Icon(Icons.chevron_right),
                // Discovery starts only when the page opens, never here.
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ModelPickerSettingsScreen(
                      connection: widget.connection,
                      preferences: prefs,
                      dashboardClient: widget.dashboardClient,
                      nextGen: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        SettingsItem(
          id: 'provider.oauth',
          category: SettingsCategory.connections,
          title: (l) => l.provider_oauth_title,
          builder: (context) => Card(
            child: ListTile(
              leading: const Icon(Icons.login),
              title: Text(context.l10n.provider_oauth_title),
              subtitle: Text(context.l10n.provider_oauth_settings_subtitle),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ProviderOAuthScreen(connection: widget.connection),
                ),
              ),
            ),
          ),
        ),
        if (!isParkedAutomotive)
          SettingsItem(
            id: 'privacy.discover_directories',
            category: SettingsCategory.security,
            title: (l) => l.ng_discover_setting_title,
            summary: (l) => l.ng_discover_setting_subtitle,
            terms: (l) =>
                '${l.ng_discover_title} ${l.ng_discover_setting_title} ${l.ng_discover_setting_subtitle}',
            targets: [
              SettingsTarget(
                'privacy.discover_directories',
                (l) => l.ng_discover_setting_title,
                const ValueKey('settings-discover-directories-switch'),
              ),
            ],
            builder: (context) => ValueListenableBuilder<bool>(
              valueListenable: nextGenDiscoverNoticeAccepted,
              builder: (context, _, _) {
                final accepted = NextGenPreferences.discoverNoticeAccepted(
                  prefs,
                );
                return Card(
                  child: SwitchListTile(
                    key: const ValueKey('settings-discover-directories-switch'),
                    secondary: const Icon(Icons.explore_outlined),
                    title: Text(context.l10n.ng_discover_setting_title),
                    subtitle: Text(context.l10n.ng_discover_setting_subtitle),
                    value: accepted,
                    onChanged: (value) => unawaited(
                      NextGenPreferences.setDiscoverNoticeAccepted(
                        prefs,
                        value,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        SettingsItem(
          id: 'about.privacy',
          category: SettingsCategory.security,
          title: (l) => l.privacy_policy,
          builder: (context) => Card(
            child: ListTile(
              key: const ValueKey('privacy-policy-link'),
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(context.l10n.privacy_policy),
              trailing: const Icon(Icons.open_in_new),
              onTap: openAresPrivacyPolicy,
            ),
          ),
        ),
        SettingsItem(
          id: 'backup',
          category: SettingsCategory.security,
          title: (l) => l.backup_restore,
          builder: (_) => ConfigBackupCard(
            onExport: _exportConfig,
            onDeliverExport: _deliverExport,
            onPickBackupFile: _pickBackupFile,
            onImport: _importConfig,
          ),
        ),
        SettingsItem(
          id: 'about',
          category: SettingsCategory.about,
          title: (l) => l.about,
          terms: (l) => l.ng_licences,
          builder: (_) => _AboutCard(),
        ),
        ...widget.extraItems.where(
          (item) => item.id == 'ng.connection.sign-out',
        ),
      ],
    );
  }

  ConfigBackupIo _backupIo() {
    return ConfigBackupIo(connectionManager: _manager);
  }

  Future<String> _exportConfig(String passphrase) {
    return _backupIo().exportEncrypted(passphrase);
  }

  Future<String?> _deliverExport(String contents) {
    return _backupIo().deliverExport(contents);
  }

  Future<String?> _pickBackupFile() {
    return _backupIo().pickBackupFile();
  }

  Future<ConfigImportResult> _importConfig(
    String contents,
    String passphrase,
    ConfigImportMode mode,
  ) async {
    final result = await _backupIo().importEncrypted(
      contents,
      passphrase,
      mode,
    );
    if (mounted) {
      // Re-read palette, brightness and text size without replacing any routes.
      context
          .findAncestorStateOfType<HermesAppState>()
          ?.refreshAppearancePreferences();
    }
    return result;
  }

  Widget _infoRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: HermesTokens.of(context).muted,
            ),
          ),
        ),
        Expanded(child: Text(value, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

/// About card that reads the real version from package_info_plus.
class _AboutCard extends StatefulWidget {
  @override
  State<_AboutCard> createState() => _AboutCardState();
}

class _AboutCardState extends State<_AboutCard> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _version = '${info.version}+${info.buildNumber}');
    } catch (_) {
      if (!mounted) return;
      setState(() => _version = 'unknown');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.hermes_agent_for_android,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.version_label(_version.isNotEmpty ? _version : '…'),
            ),
            const SizedBox(height: 8),
            Text(
              context
                  .l10n
                  .browse_and_manage_your_hermes_agent_sessions_from_your_phone,
              style: TextStyle(color: HermesTokens.of(context).muted),
            ),
            const Divider(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(MaterialLocalizations.of(context).licensesPageTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                registerAppLicenses();
                showLicensePage(
                  context: context,
                  applicationName: context.l10n.hermes_agent_for_android,
                  applicationVersion: _version,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AutoSpeakToggle extends StatelessWidget {
  const _AutoSpeakToggle();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: autoSpeakRepliesEnabled,
      builder: (context, enabled, _) => Card(
        child: SwitchListTile(
          secondary: const Icon(Icons.record_voice_over_outlined),
          title: Text(context.l10n.auto_speak_replies_title),
          subtitle: Text(context.l10n.auto_speak_replies_subtitle),
          value: enabled,
          onChanged: (on) => unawaited(AutoSpeakRepliesStore.setEnabled(on)),
        ),
      ),
    );
  }
}

class _BargeInToggle extends StatelessWidget {
  const _BargeInToggle();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: bargeInEnabled,
      builder: (context, enabled, _) => Card(
        child: SwitchListTile(
          secondary: const Icon(Icons.mic_outlined),
          title: Text(context.l10n.barge_in_title),
          subtitle: Text(context.l10n.barge_in_subtitle),
          value: enabled,
          onChanged: (on) => unawaited(BargeInPreferenceStore.setEnabled(on)),
        ),
      ),
    );
  }
}

class _PromptCacheSettingsCard extends StatefulWidget {
  const _PromptCacheSettingsCard({required this.preferences});

  final SharedPreferences preferences;

  @override
  State<_PromptCacheSettingsCard> createState() =>
      _PromptCacheSettingsCardState();
}

class _PromptCacheSettingsCardState extends State<_PromptCacheSettingsCard> {
  @override
  void initState() {
    super.initState();
    if (widget.preferences.containsKey(
          PromptCacheUiPreferenceStore.statusStorageKey,
        ) ||
        widget.preferences.containsKey(
          PromptCacheUiPreferenceStore.animationStorageKey,
        )) {
      PromptCacheUiPreferenceStore.loadFromPrefs(widget.preferences);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([
        promptCacheStatusEnabled,
        promptCacheAnimationEnabled,
      ]),
      builder: (context, _) {
        final statusEnabled = promptCacheStatusEnabled.value;
        final animateEnabled = promptCacheAnimationEnabled.value;
        return Card(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                key: const ValueKey('settings-prompt-cache-status-switch'),
                secondary: const Icon(Icons.local_fire_department_outlined),
                title: Text(l.ng_cacheui_setting_status_title),
                subtitle: Text(l.ng_cacheui_setting_status_subtitle),
                value: statusEnabled,
                onChanged: (on) => unawaited(
                  PromptCacheUiPreferenceStore.setStatusEnabled(
                    on,
                    widget.preferences,
                  ),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                key: const ValueKey('settings-prompt-cache-animation-switch'),
                secondary: const Icon(Icons.motion_photos_on_outlined),
                title: Text(l.ng_cacheui_setting_animate_title),
                subtitle: Text(
                  statusEnabled
                      ? l.ng_cacheui_setting_animate_subtitle
                      : l.ng_cacheui_setting_animate_disabled_hint,
                ),
                value: animateEnabled,
                onChanged: statusEnabled
                    ? (on) => unawaited(
                        PromptCacheUiPreferenceStore.setAnimationEnabled(
                          on,
                          widget.preferences,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VoicePicker extends StatefulWidget {
  @override
  State<_VoicePicker> createState() => _VoicePickerState();
}

class _VoicePickerState extends State<_VoicePicker> {
  final FlutterTts _tts = FlutterTts();
  final List<Map<String, String>> _voices = [];
  String? _selectedVoiceName;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedVoiceName = prefs.getString('voice_name');

    try {
      final raw = await _tts.getVoices;
      if (raw is List && raw.isNotEmpty) {
        for (final item in raw) {
          if (item is Map) {
            final m = <String, String>{};
            m['name'] = (item['name'] ?? '').toString();
            m['locale'] = (item['locale'] ?? '').toString();
            if (m['name']!.isNotEmpty) _voices.add(m);
          }
        }
      }
    } catch (_) {}

    if (_voices.isEmpty) {
      try {
        final raw = await _tts.getLanguages;
        final seen = <String>{};
        if (raw is List) {
          for (final item in raw) {
            final lang = item.toString();
            if (lang.isNotEmpty && seen.add(lang)) {
              _voices.add({'name': lang, 'locale': lang});
            }
          }
        }
      } catch (_) {}
    }

    _voices.sort((a, b) => (a['locale'] ?? '').compareTo(b['locale'] ?? ''));

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _set(Map<String, String>? voice) async {
    final prefs = await SharedPreferences.getInstance();
    if (voice == null) {
      await prefs.remove('voice_name');
      await prefs.remove('voice_locale');
      // Check immediately before setState: the awaits above can outlive the
      // widget, and a mounted check before them does not cover the gap.
      if (!mounted) return;
      setState(() => _selectedVoiceName = null);
    } else {
      final name = voice['name'] ?? '';
      final locale = voice['locale'] ?? '';
      await prefs.setString('voice_name', name);
      await prefs.setString('voice_locale', locale);
      if (!mounted) return;
      setState(() => _selectedVoiceName = name);
    }
  }

  String _voiceLabel(Map<String, String> voice) {
    final name = voice['name'] ?? '';
    final locale = voice['locale'] ?? '';
    if (name == locale) return locale;
    final gender = name.contains('male')
        ? '(male)'
        : name.contains('female')
        ? '(female)'
        : '';
    return '$locale $gender  [$name]';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_voices.isEmpty) {
      return Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            context.l10n.no_tts_voices_found_ninstall_google_text_to_speech_and,
            style: TextStyle(color: HermesTokens.of(context).muted),
          ),
        ),
      );
    }

    final items = <DropdownMenuItem<Map<String, String>?>>[
      DropdownMenuItem(
        value: null,
        child: Text(context.l10n.auto_device_default),
      ),
      ..._voices.map(
        (v) => DropdownMenuItem(
          value: v,
          child: Text(
            _voiceLabel(v),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];

    final current = _selectedVoiceName != null
        ? _voices.where((v) => v['name'] == _selectedVoiceName).firstOrNull
        : null;

    return DropdownButtonFormField<Map<String, String>?>(
      initialValue: current,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: context.l10n.voice,
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: items,
      onChanged: _set,
    );
  }
}

/// Desktop-parity notification settings: one master switch, a toggle per kind,
/// and the same "send test" affordance so a silent OS-level block is visible
/// instead of looking like a dead feature.
class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings();

  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermission(requestPermission: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPermission();
  }

  void _refreshPermission({bool requestPermission = false}) {
    // Keep the visible hint in sync after returning from OS Settings without
    // asking again. Only the initial foreground visit may request permission.
    unawaited(
      TurnNotificationService.shared
          .ensureInitialized(requestPermission: requestPermission)
          .then((_) {
            if (mounted) setState(() {});
          }),
    );
  }

  static String kindLabel(AppLocalizations l10n, HermesNotificationKind kind) =>
      switch (kind) {
        HermesNotificationKind.approval => l10n.approval_needed,
        HermesNotificationKind.input => l10n.input_needed,
        HermesNotificationKind.turnDone => l10n.response_complete,
        HermesNotificationKind.turnError => l10n.turn_failed,
        HermesNotificationKind.backgroundDone => l10n.background_task_completed,
        HermesNotificationKind.credits => l10n.credit_notifications,
        HermesNotificationKind.plugin => l10n.plugin_notifications,
        HermesNotificationKind.newFreeModels =>
          l10n.ng_free_models_notify_new_title,
        HermesNotificationKind.assignedFreeModelUnavailable =>
          l10n.ng_free_models_notify_unavailable_title,
      };

  static String _kindDescription(
    BuildContext context,
    HermesNotificationKind kind,
  ) => switch (kind) {
    HermesNotificationKind.approval => context.l10n.approval_needed_description,
    HermesNotificationKind.input => context.l10n.input_needed_description,
    HermesNotificationKind.turnDone =>
      context.l10n.response_complete_description,
    HermesNotificationKind.turnError => context.l10n.turn_failed_description,
    HermesNotificationKind.backgroundDone =>
      context.l10n.background_task_completed_description,
    HermesNotificationKind.credits =>
      context.l10n.credit_notifications_description,
    HermesNotificationKind.plugin =>
      context.l10n.plugin_notifications_description,
    HermesNotificationKind.newFreeModels =>
      context.l10n.ng_free_models_notify_new_hint,
    HermesNotificationKind.assignedFreeModelUnavailable =>
      context.l10n.ng_free_models_notify_unavailable_hint,
  };

  Future<void> _sendTest() async {
    final ok = await TurnNotificationService.shared.sendTestNotification(
      title: context.l10n.test_notification_title,
      body: context.l10n.test_notification_body,
    );
    if (!mounted) return;
    setState(() {});
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? context.l10n.test_notification_sent
                : context.l10n.test_notification_unsupported,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<NotificationPrefs>(
      valueListenable: notificationPrefs,
      builder: (context, prefs, _) => Card(
        child: Column(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
              title: Text(context.l10n.enable_notifications),
              subtitle: Text(context.l10n.enable_notifications_description),
              value: prefs.enabled,
              onChanged: (on) async {
                await NotificationPrefsStore.setEnabled(on);
                if (!on) {
                  await TurnNotificationService.shared.cancelAllOngoingChats();
                }
              },
            ),
            CompletionSoundSettings(prefs: prefs),
            for (final kind in HermesNotificationKind.values) ...[
              const Divider(height: 1),
              SwitchListTile(
                key: ValueKey('notifications-${kind.name}'),
                title: Text(kindLabel(context.l10n, kind)),
                subtitle: Text(_kindDescription(context, kind)),
                value: prefs.enabled && prefs.kinds[kind] == true,
                onChanged: prefs.enabled
                    ? (on) {
                        if (kind == HermesNotificationKind.newFreeModels ||
                            kind ==
                                HermesNotificationKind
                                    .assignedFreeModelUnavailable) {
                          final settings = context
                              .findAncestorWidgetOfExactType<SettingsScreen>();
                          final manager = settings?.connectionManager;
                          if (settings != null && manager != null) {
                            unawaited(
                              FreeModelsMonitorRegistry.forSavedConnection(
                                manager,
                                settings.connection,
                                dashboardClient: settings.dashboardClient,
                              ).setNotificationKindEnabled(kind, on),
                            );
                            return;
                          }
                        }
                        unawaited(NotificationPrefsStore.setKind(kind, on));
                      }
                    : null,
              ),
            ],
            const Divider(height: 1),
            ListTile(
              key: const ValueKey('classic-open-free-models'),
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(context.l10n.ng_free_models_open_monitor),
              onTap: () {
                final settings = context
                    .findAncestorWidgetOfExactType<SettingsScreen>();
                final manager = settings?.connectionManager;
                if (settings != null && manager != null) {
                  FreeModelsMonitorRegistry.forSavedConnection(
                    manager,
                    settings.connection,
                    dashboardClient: settings.dashboardClient,
                  );
                  unawaited(openFreeModelsPage(context, prefs: manager.prefs));
                }
              },
            ),
            const Divider(height: 1),
            ListTile(
              key: const ValueKey('notifications-test'),
              leading: const Icon(Icons.send_outlined),
              title: Text(context.l10n.send_test_notification),
              onTap: () => unawaited(_sendTest()),
            ),
            const Divider(height: 1),
            ListTile(
              key: const ValueKey('classic-recent-notifications'),
              leading: const Icon(Icons.history),
              title: Text(context.l10n.ng_recent_notifications),
              subtitle: Text(
                isWindowsPlatform
                    ? context.l10n.windows_notification_diagnostics
                    : context.l10n.ng_recent_notifications_hint,
              ),
              onTap: () => unawaited(RecentNotificationsSheet.show(context)),
            ),
            if (!TurnNotificationService.shared.permissionGranted) ...[
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  Icons.warning_amber_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  isWindowsPlatform
                      ? context.l10n.windows_notifications_blocked
                      : context.l10n.notifications_permission_denied,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
