// The in-app "What's new" notes, newest release first.
//
// Every release adds its entry at the top: test/release_identity_test.dart
// fails when the first entry is not the pubspec version. Keep earlier
// entries of the same release line so a user who skipped one still sees it.
import 'package:flutter/foundation.dart';

import '../../l10n/app_localizations.dart';
import '../play_build.dart';

class ReleaseNoteItem {
  const ReleaseNoteItem(this.text, {this.platforms});

  final String Function(AppLocalizations l10n) text;

  /// Platforms the item applies to; null means every platform.
  final Set<TargetPlatform>? platforms;
}

class ReleaseNote {
  const ReleaseNote(this.version, this.items);

  final String version;
  final List<ReleaseNoteItem> items;
}

String _quotaBooster538(AppLocalizations l) => l.whats_new_538_quota_booster;
String _runWhenIdle539(AppLocalizations l) => l.whats_new_539_run_when_idle;
String _sidebarShortcuts5310(AppLocalizations l) =>
    l.whats_new_5310_sidebar_shortcuts;
String _runWhenIdleSignIn5310(AppLocalizations l) =>
    l.whats_new_5310_run_when_idle_sign_in;
String _toolbar540(AppLocalizations l) => l.whats_new_540_toolbar;
String _pushPreviews540(AppLocalizations l) => l.whats_new_540_push_previews;
String _scroll540(AppLocalizations l) => l.whats_new_540_scroll;
String _bubbles540(AppLocalizations l) => l.whats_new_540_bubbles;
String _readAloud540(AppLocalizations l) => l.whats_new_540_read_aloud;
String _questions540(AppLocalizations l) => l.whats_new_540_questions;
String _render540(AppLocalizations l) => l.whats_new_540_render;
String _look540(AppLocalizations l) => l.whats_new_540_look;
String _tailnet540(AppLocalizations l) => l.whats_new_540_tailnet;
String _car540(AppLocalizations l) => l.whats_new_540_car;
String _groupTasks550(AppLocalizations l) => l.whats_new_550_group_tasks;
String _tailscale551(AppLocalizations l) => l.whats_new_551_tailscale;
String _firstRun552(AppLocalizations l) => l.whats_new_552_first_run;
String _existing552(AppLocalizations l) => l.whats_new_552_existing;
String _nous552(AppLocalizations l) => l.whats_new_552_nous;
String _deleteTasks552(AppLocalizations l) => l.whats_new_552_delete_tasks;
String _groupsModels556(AppLocalizations l) => l.whats_new_556_groups_models;
String _reliability555(AppLocalizations l) => l.whats_new_555_reliability;
String _commands554(AppLocalizations l) => l.whats_new_554_commands;
String _asksYou550(AppLocalizations l) => l.whats_new_550_asks_you;
String _groupsProfiles550(AppLocalizations l) =>
    l.whats_new_550_groups_profiles;
String _localHermes550(AppLocalizations l) => l.whats_new_550_local_hermes;
String _serverUpdateRetry541(AppLocalizations l) =>
    l.whats_new_541_server_update_retry;
const _desktop537 = {
  TargetPlatform.macOS,
  TargetPlatform.windows,
  TargetPlatform.linux,
};
String _enterSends537(AppLocalizations l) => l.whats_new_537_enter_sends;
String _sendButtonSpacing537(AppLocalizations l) =>
    l.whats_new_537_send_button_spacing;
String _contextMeterDefault536(AppLocalizations l) =>
    l.whats_new_536_context_meter_default;
String _statusChipsKeyboard536(AppLocalizations l) =>
    l.whats_new_536_status_chips_keyboard;
String _serverUpdateSsh536(AppLocalizations l) =>
    l.whats_new_536_server_update_ssh;
String _gatewayHtmlPreview535(AppLocalizations l) =>
    l.whats_new_535_gateway_html_preview;
String _statusBarCollapse535(AppLocalizations l) =>
    l.whats_new_535_status_bar_collapse;
String _customHeadersAuth535(AppLocalizations l) =>
    l.whats_new_535_custom_headers_auth;
String _freeModelsDeadline534(AppLocalizations l) =>
    l.whats_new_534_free_models_deadline;
String _videoCleanup534(AppLocalizations l) => l.whats_new_534_video_cleanup;
String _guidedMaintenance533(AppLocalizations l) =>
    l.whats_new_533_guided_maintenance;
String _groupLabelsFiles533(AppLocalizations l) =>
    l.whats_new_533_group_labels_files;
String _kanbanBar532(AppLocalizations l) => l.whats_new_532_kanban_bar;
String _groupActivity532(AppLocalizations l) => l.whats_new_532_group_activity;
String _maintenance531(AppLocalizations l) => l.whats_new_531_maintenance;
String _pickerPolish531(AppLocalizations l) => l.whats_new_531_picker_polish;
String _managed531(AppLocalizations l) => l.whats_new_531_managed_server;
String _bots531(AppLocalizations l) => l.whats_new_531_inline_bots;
String _botLimits531(AppLocalizations l) => l.whats_new_531_bot_limits;
String _sharing531(AppLocalizations l) => l.whats_new_531_shared_context;
String _groups531(AppLocalizations l) => l.whats_new_531_group_feedback;
String _discover531(AppLocalizations l) => l.whats_new_531_discover_feedback;
String _htmlFiles531(AppLocalizations l) => l.whats_new_531_html_files;
String _groupCompletion531(AppLocalizations l) =>
    l.whats_new_531_group_completion;
String _browserPrecision531(AppLocalizations l) =>
    l.whats_new_531_browser_precision;
String _rooms530(AppLocalizations l) => l.whats_new_530_rooms;
String _browser530(AppLocalizations l) => l.whats_new_530_browser;
String _discover530(AppLocalizations l) => l.whats_new_530_discover;
String _workspace530(AppLocalizations l) => l.whats_new_530_workspace;
String _voice530(AppLocalizations l) => l.whats_new_530_voice;
String _models530(AppLocalizations l) => l.whats_new_530_models;
String _tailnet530(AppLocalizations l) => l.whats_new_530_tailnet;

String _questions524(AppLocalizations l) => l.whats_new_524_questions;
String _mentions523(AppLocalizations l) => l.whats_new_523_mentions;
String _fallbacks522(AppLocalizations l) => l.whats_new_522_fallbacks;
String _fixes522(AppLocalizations l) => l.whats_new_522_fixes;
String _agentsStatus521(AppLocalizations l) => l.whats_new_521_agents_status;
String _agentsSetup521(AppLocalizations l) => l.whats_new_521_agents_setup;
String _bubbles521(AppLocalizations l) => l.whats_new_521_bubbles;
String _localModels521(AppLocalizations l) => l.whats_new_521_local_models;
String _genui521(AppLocalizations l) => l.whats_new_521_genui;
String _highlights521(AppLocalizations l) => l.whats_new_521_highlights;
String _returnKey521(AppLocalizations l) => l.whats_new_521_return_key;
String _skate521(AppLocalizations l) => l.whats_new_521_skate;
String _picker520(AppLocalizations l) => l.whats_new_520_picker;
String _widgets520(AppLocalizations l) => l.whats_new_520_widgets;
String _widgetsBrowser520(AppLocalizations l) =>
    l.whats_new_520_widgets_browser;
String _context520(AppLocalizations l) => l.whats_new_520_context;
String _localHermes520(AppLocalizations l) => l.whats_new_520_local_hermes;
String _installGame520(AppLocalizations l) => l.whats_new_520_install_game;
String _agents520(AppLocalizations l) => l.whats_new_520_agents;
String _skate520(AppLocalizations l) => l.whats_new_520_skate;
String _slider512(AppLocalizations l) => l.whats_new_512_slider;
String _links511(AppLocalizations l) => l.whats_new_511_links;
String _nextgen510(AppLocalizations l) => l.whats_new_510_nextgen;
String _picker510(AppLocalizations l) => l.whats_new_510_picker;
String _slider510(AppLocalizations l) => l.whats_new_510_slider;
String _notifications510(AppLocalizations l) => l.whats_new_510_notifications;
// The Google Play build has no screen reading or control, like iOS.
String _phoneUse510(AppLocalizations l) =>
    isPlayBuild ? l.whats_new_510_phone_use_ios : l.whats_new_510_phone_use;
String _phoneUse510Ios(AppLocalizations l) => l.whats_new_510_phone_use_ios;
String _playPackaging506(AppLocalizations l) => l.whats_new_506_play_packaging;
String _contextMeter505(AppLocalizations l) => l.whats_new_505_context_meter;
String _profiles504(AppLocalizations l) => l.whats_new_504_profiles;
String _dictation503(AppLocalizations l) => l.whats_new_503_dictation;
String _drafts502(AppLocalizations l) => l.whats_new_502_drafts;
String _sidebar501(AppLocalizations l) => l.whats_new_501_sidebar;
String _popup501(AppLocalizations l) => l.whats_new_501_popup;
String _workspace500(AppLocalizations l) => l.whats_new_500_workspace;
String _terminals500(AppLocalizations l) => l.whats_new_500_terminals;
String _fleet500(AppLocalizations l) => l.whats_new_500_fleet;
String _voice500(AppLocalizations l) => l.whats_new_500_voice;
String _history500(AppLocalizations l) => l.whats_new_500_history;
String _models500(AppLocalizations l) => l.whats_new_500_models;
String _fixes500(AppLocalizations l) => l.whats_new_500_fixes;
String _languages500(AppLocalizations l) => l.whats_new_500_languages;

const List<ReleaseNote> releaseNotes = [
  ReleaseNote('5.5.6', [ReleaseNoteItem(_groupsModels556)]),
  ReleaseNote('5.5.5', [ReleaseNoteItem(_reliability555)]),
  ReleaseNote('5.5.4', [ReleaseNoteItem(_commands554)]),
  ReleaseNote('5.5.3', [
    ReleaseNoteItem(_firstRun552),
    ReleaseNoteItem(_existing552),
    ReleaseNoteItem(_nous552),
    ReleaseNoteItem(_deleteTasks552),
  ]),
  ReleaseNote('5.5.1', [
    ReleaseNoteItem(_tailscale551, platforms: {TargetPlatform.android}),
  ]),
  ReleaseNote('5.5.0', [
    ReleaseNoteItem(_groupTasks550),
    ReleaseNoteItem(_asksYou550),
    ReleaseNoteItem(_groupsProfiles550),
    // On-device Hermes is new here only on the phone and tablet builds.
    ReleaseNoteItem(_localHermes550, platforms: {TargetPlatform.iOS}),
  ]),
  ReleaseNote('5.4.1', [ReleaseNoteItem(_serverUpdateRetry541)]),
  ReleaseNote('5.4.0', [
    ReleaseNoteItem(_toolbar540),
    ReleaseNoteItem(_pushPreviews540),
    ReleaseNoteItem(_scroll540),
    ReleaseNoteItem(_bubbles540),
    ReleaseNoteItem(_readAloud540),
    ReleaseNoteItem(_questions540),
    ReleaseNoteItem(_render540),
    ReleaseNoteItem(_look540),
    // Built-in Tailscale is only in the Android builds, like 5.3.0's note.
    ReleaseNoteItem(_tailnet540, platforms: {TargetPlatform.android}),
    ReleaseNoteItem(_car540, platforms: {TargetPlatform.android}),
  ]),
  ReleaseNote('5.3.10', [
    ReleaseNoteItem(_sidebarShortcuts5310),
    ReleaseNoteItem(_runWhenIdleSignIn5310),
  ]),
  ReleaseNote('5.3.9', [ReleaseNoteItem(_runWhenIdle539)]),
  ReleaseNote('5.3.8', [ReleaseNoteItem(_quotaBooster538)]),
  ReleaseNote('5.3.7', [
    ReleaseNoteItem(_enterSends537, platforms: _desktop537),
    ReleaseNoteItem(_sendButtonSpacing537, platforms: _desktop537),
  ]),
  ReleaseNote('5.3.6', [
    ReleaseNoteItem(_contextMeterDefault536),
    ReleaseNoteItem(_statusChipsKeyboard536),
    ReleaseNoteItem(_serverUpdateSsh536),
  ]),
  ReleaseNote('5.3.5', [
    ReleaseNoteItem(_gatewayHtmlPreview535),
    ReleaseNoteItem(_statusBarCollapse535),
    ReleaseNoteItem(_customHeadersAuth535),
  ]),
  ReleaseNote('5.3.4', [
    ReleaseNoteItem(_freeModelsDeadline534),
    ReleaseNoteItem(_videoCleanup534),
  ]),
  ReleaseNote('5.3.3', [
    ReleaseNoteItem(_guidedMaintenance533),
    ReleaseNoteItem(_groupLabelsFiles533),
  ]),
  ReleaseNote('5.3.2', [
    ReleaseNoteItem(_kanbanBar532),
    ReleaseNoteItem(_groupActivity532),
  ]),
  ReleaseNote('5.3.1', [
    ReleaseNoteItem(_managed531),
    ReleaseNoteItem(_bots531),
    ReleaseNoteItem(_botLimits531),
    ReleaseNoteItem(_sharing531),
    ReleaseNoteItem(_groups531),
    ReleaseNoteItem(_discover531),
    ReleaseNoteItem(_htmlFiles531),
    ReleaseNoteItem(_groupCompletion531),
    ReleaseNoteItem(_browserPrecision531),
    ReleaseNoteItem(_maintenance531),
    ReleaseNoteItem(_pickerPolish531),
    ReleaseNoteItem(_rooms530),
    ReleaseNoteItem(_browser530),
    ReleaseNoteItem(_discover530),
    ReleaseNoteItem(_workspace530),
    ReleaseNoteItem(_voice530),
    ReleaseNoteItem(_models530),
    ReleaseNoteItem(_tailnet530, platforms: {TargetPlatform.android}),
  ]),
  ReleaseNote('5.3.0', [
    ReleaseNoteItem(_rooms530),
    ReleaseNoteItem(_browser530),
    ReleaseNoteItem(_discover530),
    ReleaseNoteItem(_workspace530),
    ReleaseNoteItem(_voice530),
    ReleaseNoteItem(_models530),
    ReleaseNoteItem(_tailnet530, platforms: {TargetPlatform.android}),
  ]),
  ReleaseNote('5.2.4', [ReleaseNoteItem(_questions524)]),
  ReleaseNote('5.2.3', [ReleaseNoteItem(_mentions523)]),
  ReleaseNote('5.2.2', [
    ReleaseNoteItem(_fallbacks522),
    ReleaseNoteItem(_fixes522),
  ]),
  ReleaseNote('5.2.1', [
    ReleaseNoteItem(_agentsStatus521),
    ReleaseNoteItem(_agentsSetup521),
    ReleaseNoteItem(
      _bubbles521,
      platforms: {
        TargetPlatform.android,
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      },
    ),
    ReleaseNoteItem(
      _localModels521,
      platforms: {TargetPlatform.windows, TargetPlatform.linux},
    ),
    ReleaseNoteItem(_genui521),
    ReleaseNoteItem(_highlights521),
    ReleaseNoteItem(
      _returnKey521,
      platforms: {TargetPlatform.android, TargetPlatform.iOS},
    ),
    ReleaseNoteItem(_skate521),
  ]),
  ReleaseNote('5.2.0', [
    ReleaseNoteItem(_agents520),
    ReleaseNoteItem(_picker520),
    ReleaseNoteItem(
      _widgets520,
      platforms: {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      },
    ),
    ReleaseNoteItem(_widgetsBrowser520, platforms: {TargetPlatform.linux}),
    ReleaseNoteItem(_context520),
    ReleaseNoteItem(
      _localHermes520,
      platforms: {TargetPlatform.windows, TargetPlatform.linux},
    ),
    ReleaseNoteItem(
      _installGame520,
      platforms: {TargetPlatform.windows, TargetPlatform.linux},
    ),
    ReleaseNoteItem(_skate520),
  ]),
  ReleaseNote('5.1.2', [ReleaseNoteItem(_slider512)]),
  ReleaseNote('5.1.1', [ReleaseNoteItem(_links511)]),
  ReleaseNote('5.1.0', [
    ReleaseNoteItem(_nextgen510),
    ReleaseNoteItem(_picker510),
    ReleaseNoteItem(_slider510),
    ReleaseNoteItem(_notifications510),
    ReleaseNoteItem(_phoneUse510, platforms: {TargetPlatform.android}),
    ReleaseNoteItem(_phoneUse510Ios, platforms: {TargetPlatform.iOS}),
  ]),
  ReleaseNote('5.0.6', [
    ReleaseNoteItem(_playPackaging506, platforms: {TargetPlatform.android}),
  ]),
  ReleaseNote('5.0.5', [ReleaseNoteItem(_contextMeter505)]),
  ReleaseNote('5.0.4', [ReleaseNoteItem(_profiles504)]),
  ReleaseNote('5.0.3', [ReleaseNoteItem(_dictation503)]),
  ReleaseNote('5.0.2', [ReleaseNoteItem(_drafts502)]),
  ReleaseNote('5.0.1', [
    ReleaseNoteItem(_sidebar501, platforms: {TargetPlatform.android}),
    ReleaseNoteItem(_popup501),
  ]),
  ReleaseNote('5.0.0', [
    ReleaseNoteItem(_workspace500),
    ReleaseNoteItem(_terminals500),
    ReleaseNoteItem(_fleet500),
    ReleaseNoteItem(_voice500),
    ReleaseNoteItem(_history500),
    ReleaseNoteItem(_models500),
    ReleaseNoteItem(_fixes500),
    ReleaseNoteItem(_languages500),
  ]),
];

/// Negative, zero or positive as [a] is older than, equal to or newer than
/// [b]. Compares the dotted numbers; anything after a `-` or `+` is ignored.
int compareReleaseVersions(String a, String b) {
  List<int> parts(String v) => [
    for (final p in v.split(RegExp(r'[-+]')).first.split('.'))
      int.tryParse(p) ?? 0,
  ];
  final x = parts(a);
  final y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}
