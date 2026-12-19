// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get ng_discover_operation_preparing => 'Preparing action…';

  @override
  String get ng_discover_operation_confirm => 'Review and confirm';

  @override
  String get ng_discover_operation_updating => 'Updating on gateway…';

  @override
  String get ng_discover_operation_verifying => 'Checking gateway state…';

  @override
  String get ng_discover_operation_ready => 'Ready on gateway';

  @override
  String get ng_discover_operation_unknown =>
      'Outcome unknown. Check the gateway before retrying.';

  @override
  String get ng_discover_operation_failed => 'Action failed';

  @override
  String get ng_discover_operation_check => 'Check gateway state';

  @override
  String get ng_discover_operation_setup_help =>
      'Configure the listed keys or services on the gateway. Enable the item or restart manually if required.';

  @override
  String get ng_discover_operation_no_percentage =>
      'The gateway does not report percentage progress.';

  @override
  String get ng_discover_operation_not_started =>
      'Action not started. Refresh and check permissions.';

  @override
  String ng_discover_operation_confirm_update(String name) {
    return 'Update $name?';
  }

  @override
  String get ng_discover_operation_update_ref_notice =>
      'The gateway selects the update revision. The displayed commit is the current catalogue reference; check the installed version afterward.';

  @override
  String get ng_shared_title => 'Bot context & sync';

  @override
  String get ng_shared_legacy => 'Local only · text, this device';

  @override
  String get ng_shared_sync => 'Shared history & attachments · synced links';

  @override
  String get ng_shared_scope =>
      'Shared turns receive public user/assistant history through your tagged message, images and UTF-8 text, Markdown, CSV or JSON. Each bot uses its own model, tools and normal usage. Source credentials, system policy and tools are not imported. Replies do not feed the main chat. Enable before uploading files; older unverified files must be reattached. PDF, office files, audio and video are not supported.';

  @override
  String get ng_shared_consent =>
      'I consent to sharing history and eligible attachments with the selected local profiles, extra normal model usage, and this server\'s target allowlist change.';

  @override
  String get ng_shared_prerequisite =>
      'A compatible published Hermes build is required. Host updates follow the server\'s release channel; they cannot install this unpublished feature commit. Use the existing maintenance checks, review and confirm any update, confirm restart separately if offered, then reconnect and recheck here.';

  @override
  String get ng_shared_maintenance => 'Server update & maintenance';

  @override
  String get ng_shared_enable => 'Enable & use shared bot turns';

  @override
  String get ng_shared_disable => 'Disable server sharing';

  @override
  String get ng_shared_recheck => 'Recheck server & synced turns';

  @override
  String get ng_shared_targets => 'Allowed local target profiles (up to 8)';

  @override
  String get ng_shared_enabled => 'Server sharing enabled';

  @override
  String get ng_shared_disabled => 'Server sharing disabled';

  @override
  String get ng_shared_unavailable =>
      'Shared turns need a compatible server update. No local fallback was started.';

  @override
  String get ng_shared_protocol_error =>
      'The server returned an incompatible sharing response. No local fallback was started.';

  @override
  String get ng_shared_unknown =>
      'Sharing confirmation is unavailable. Recheck the server; this device will not retry a bot submission automatically.';

  @override
  String ng_shared_refused(String reason) {
    return 'Server sharing refused ($reason). No local fallback was started.';
  }

  @override
  String get ng_shared_pending =>
      'Awaiting source/server confirmation. No bot submission will be retried automatically.';

  @override
  String ng_shared_receipt(int rows, int tokens, int attachments) {
    return 'Source snapshot: $rows stored rows · ~$tokens estimated tokens · $attachments attachments';
  }

  @override
  String get ng_shared_truncated =>
      'Earlier history was omitted to fit the source snapshot limit.';

  @override
  String ng_shared_omitted(int count) {
    return 'Public messages omitted for context limits: $count';
  }

  @override
  String get ng_shared_preview_error =>
      'The authorised attachment could not be read or verified. Recheck server access.';

  @override
  String get whats_new_530_rooms =>
      'Rooms open as live agent conversations, with public activity, a pinned composer, older history and a room-agent @ picker.';

  @override
  String get whats_new_530_browser =>
      'Browse with the agent browser, pin page annotations to chat and zoom the host browser view locally.';

  @override
  String get whats_new_530_discover =>
      'Discover skills and plugins, manage MCP servers and check updates with clearer retry feedback.';

  @override
  String get whats_new_530_workspace =>
      'Find More items and settings, organise agent chats and jump through long transcripts with references and a timeline.';

  @override
  String get whats_new_530_voice =>
      'Use streaming dictation and spoken replies when supported by your gateway, with a fallback for speech playback.';

  @override
  String get whats_new_530_models =>
      'Browse free models and monitor availability; on-device models still depend on your device and build.';

  @override
  String get whats_new_530_tailnet =>
      'Set up an embedded Tailscale connection where the native component is available.';

  @override
  String get attachment_audio_failed =>
      'This audio could not be played. Its format or codec may not be supported, or the preview size limit was exceeded. Retry, or save or share the original file.';

  @override
  String get ng_chat_toolbar_actions => 'Chat toolbar actions';

  @override
  String get ng_chat_toolbar_actions_hint =>
      'Choose which chat tools appear as icons. Other available tools remain in More chat tools.';

  @override
  String get ng_shell_toolbar_show_title => 'Show chat title in the toolbar';

  @override
  String get ng_shell_toolbar_show_title_hint =>
      'Keeps room for the title before tool icons are added. Off lets icons use that space.';

  @override
  String get ng_shell_toolbar_customisable => 'Customisable chat toolbar';

  @override
  String get ng_shell_toolbar_customisable_hint =>
      'Choose the icons below. Off shows every available tool as an icon while it fits, as before.';

  @override
  String get ng_shell_scale_icons => 'Scale icons with text size';

  @override
  String get ng_shell_scale_icons_hint =>
      'Larger text also makes icons and their tap areas bigger, up to 1.3 times.';

  @override
  String get ng_shell_show_password => 'Show password';

  @override
  String get ng_shell_hide_password => 'Hide password';

  @override
  String get ng_shell_show_token => 'Show token';

  @override
  String get ng_shell_hide_token => 'Hide token';

  @override
  String get ng_shell_star_model => 'Star model';

  @override
  String get ng_shell_unstar_model => 'Remove star';

  @override
  String get ng_shell_remove_parent_link => 'Remove parent link';

  @override
  String get ng_shell_gateway_label => 'Name';

  @override
  String get ng_shell_gateway_label_hint =>
      'Shown in the gateway list and switcher. Only this phone uses it.';

  @override
  String get ng_shell_gateway_rename => 'Rename gateway';

  @override
  String get ng_shell_gateway_rename_title => 'Rename gateway';

  @override
  String get ng_shell_gateway_label_required => 'Enter a name';

  @override
  String get ng_shell_gateway_label_duplicate =>
      'Another gateway already has this name. You can keep it, but they will look the same.';

  @override
  String get ng_shell_gateway_rename_failed =>
      'Couldn\'t save the new name. Try again.';

  @override
  String get attachment_audio_seek => 'Audio position';

  @override
  String get maintenance_core_verified_awaiting_voice =>
      'Core updated and verified. Voice is still paused; restore it explicitly to finish.';

  @override
  String get maintenance_reconcile_voice => 'Verify pending Voice action';

  @override
  String get maintenance_reconcile_voice_consent =>
      'Observe the pending Voice stop or restore without repeating it. No service will be stopped or started and no Core files will be changed. If verification is uncertain, the action stays blocked.';

  @override
  String get whats_new_531_inline_bots =>
      'Tag bots in ordinary chats for separate replies using each bot’s own model and normal usage; the main model still responds.';

  @override
  String get whats_new_531_bot_limits =>
      'Legacy local-only turns receive no earlier history or attachments. Their links stay only on this device, outside source-server history and exports.';

  @override
  String get whats_new_531_shared_context =>
      'With a compatible published server and consent, share public history, images and UTF-8 text/Markdown/CSV/JSON with selected bots and sync links across devices. Extra model usage applies; PDF, Office, audio and video are refused.';

  @override
  String get whats_new_531_group_feedback =>
      'Group chats gain sidebar sections, rich text, a unified composer and current-agent feedback; exact session/task links need compatible server support. Settled is not project completion.';

  @override
  String get whats_new_531_maintenance =>
      'Update compatible existing servers from Settings over verified SSH. Stopping/applying, restarting and rollback each require explicit approval.';

  @override
  String get whats_new_531_picker_polish =>
      'Polish translations, catalogue-cache improvements and clearer, more accessible model-picker controls.';

  @override
  String get whats_new_531_discover_feedback =>
      'Discover improves catalogue responsiveness and makes install/update progress, setup needs and uncertain outcomes visible.';

  @override
  String get ng_inline_bot_text_only => 'Separate bot turn · text only';

  @override
  String get workspace_workers => 'Live workers';

  @override
  String get workers_unattached =>
      'Counts only. To steer a worker, choose Live workers in its attached parent chat.';

  @override
  String get ng_cards_workers_stale =>
      'The chat or connection changed since this list was read. Tap refresh to load it again.';

  @override
  String get ng_cards_workers_mismatch =>
      'The gateway reported a different session, profile or folder for this chat. Tap refresh; if it keeps happening, reopen the chat.';

  @override
  String get slash_local_arguments =>
      'This shortcut does not accept arguments here. Use the app controls; your draft was kept.';

  @override
  String get fallback_title => 'Fallback models';

  @override
  String get fallback_notice =>
      'Tried in order when the main model is unavailable. Changes apply to this profile only; save the complete list explicitly.';

  @override
  String get fallback_unavailable =>
      'Fallback settings are unavailable or invalid. Check the connection, selected profile and host version, then retry.';

  @override
  String get fallback_discovery_unavailable =>
      'Provider discovery is unavailable. Existing entries are preserved; retry to choose providers and models.';

  @override
  String get fallback_empty => 'No entries in this fallback list.';

  @override
  String get fallback_incomplete =>
      'Choose a provider and model for every entry, or remove incomplete entries before saving.';

  @override
  String get fallback_add => 'Add fallback';

  @override
  String get fallback_save => 'Save fallback list';

  @override
  String get fallback_save_failed =>
      'Could not verify the saved fallback list. Your draft is preserved. Retry saving or refresh to reload the host settings.';

  @override
  String get fallback_saved => 'Fallback list saved and verified.';

  @override
  String get fallback_legacy_title => 'Legacy fallbacks (read-only)';

  @override
  String get fallback_legacy_notice =>
      'The host also uses fallback_model after this list, skipping duplicate routes. These legacy entries are preserved, even when the list above is empty. Edit them on the host.';

  @override
  String fallback_priority(String position) {
    return 'Priority $position';
  }

  @override
  String get fallback_move_up => 'Move up';

  @override
  String get fallback_move_down => 'Move down';

  @override
  String get fallback_routing_read_only =>
      'Routing details or an unlisted provider are preserved. Edit this provider/model on the host; you can still reorder or remove the entry.';

  @override
  String get cron_model_default => 'Follow default';

  @override
  String get cron_model_notice =>
      'Applies only to this cron job. Without a pin, Hermes uses the cron default, then the main model. Manage custom models on the host.';

  @override
  String get model_management_unavailable =>
      'Model settings could not be loaded or saved. Refresh and try again.';

  @override
  String get model_management_subtitle =>
      'Main, fallback and auxiliary models for this profile';

  @override
  String get usage => 'Usage';

  @override
  String get nous_portal => 'Nous Portal';

  @override
  String get portal_menu_subtitle => 'Gateway status and recorded usage';

  @override
  String get portal_read_only =>
      'Read-only gateway data. Manage Nous authentication on the Hermes host. Subscription balances and credits are not provided by these endpoints.';

  @override
  String get portal_status => 'Gateway Portal status';

  @override
  String get portal_free_tier => 'Free-tier access (not a signed-in account)';

  @override
  String get portal_signed_in => 'Signed in';

  @override
  String get portal_signed_out => 'Not signed in';

  @override
  String get portal_account_tier => 'Account tier';

  @override
  String get portal_recorded_usage => 'Recorded usage';

  @override
  String get portal_all_providers =>
      'All providers in the selected gateway profile. Recorded zero cost does not mean a model is free.';

  @override
  String portal_period(String days) {
    return 'Last $days days';
  }

  @override
  String get portal_sessions => 'Sessions';

  @override
  String get portal_input => 'Input tokens';

  @override
  String get portal_output => 'Output tokens';

  @override
  String get portal_estimated => 'Estimated recorded cost';

  @override
  String get portal_actual => 'Actual recorded cost';

  @override
  String get portal_recorded_models => 'Recorded models';

  @override
  String get portal_no_models => 'No recorded models.';

  @override
  String get portal_unavailable =>
      'Unavailable. Check the connection, selected profile and gateway version, then retry.';

  @override
  String get paste_attachment_failed_text_kept =>
      'Could not attach the paste. The text was kept in the message.';

  @override
  String get background_task_report => 'Background task';

  @override
  String get background_process_report => 'Background process';

  @override
  String get background_report_issues =>
      'Issues reported — expand for details.';

  @override
  String get background_report_expand => 'Expand report';

  @override
  String get background_report_collapse => 'Collapse report';

  @override
  String get ng_brand_open_chat => 'Open a chat';

  @override
  String get ng_brand_recent => 'Recent';

  @override
  String get ng_brand_sidebar_hint => 'or pick a chat from the sidebar';

  @override
  String get copy_session_id => 'Copy session ID';

  @override
  String get copy_session_id_failed => 'Could not copy the session ID.';

  @override
  String get setup_interface_title => 'Choose your interface';

  @override
  String get setup_interface_classic => 'Classic';

  @override
  String get setup_interface_nextgen => 'NextGen';

  @override
  String get setup_interface_classic_description =>
      'The original Ares workspace, with full connection controls and every Classic setting.';

  @override
  String get setup_interface_nextgen_description =>
      'A newer look with one dashboard sign-in, live plans, subagents and notifications.';

  @override
  String get setup_interface_switch_later =>
      'You can switch at any time in Settings.';

  @override
  String get ng_confirm_model_switch => 'Switch model?';

  @override
  String get ng_switch => 'Switch';

  @override
  String get ng_model_confirmation_required =>
      'This model needs confirmation before it can be selected.';

  @override
  String ng_model_switches_next_turn(String model) {
    return 'Switches to $model at the next turn.';
  }

  @override
  String get ng_model_switch_not_connected =>
      'The chat is not ready for a model switch. Reopen it and try again.';

  @override
  String ng_gateway_kept_default_model(String model) {
    return 'The gateway kept $model for this chat. Pick the model again before sending.';
  }

  @override
  String get hands_free_title => 'Hands-free';

  @override
  String get hands_free_start => 'Start hands-free';

  @override
  String get hands_free_stop => 'Stop hands-free';

  @override
  String get hands_free_preparing => 'Preparing voice — wait for ready';

  @override
  String get hands_free_listening => 'Say Hey Hermes';

  @override
  String get hands_free_recording => 'Ready — speak now';

  @override
  String get hands_free_waiting => 'Waiting for Hermes';

  @override
  String get hands_free_speaking => 'Speaking — microphone off';

  @override
  String hands_free_followup(int seconds) {
    return 'Listen up to $seconds seconds';
  }

  @override
  String get hands_free_error => 'Hands-free stopped';

  @override
  String get hands_free_setup => 'Hands-free setup';

  @override
  String hands_free_preview(String transcript) {
    return 'Voice preview: $transcript';
  }

  @override
  String get hands_free_short_disclosure =>
      'Only while this chat is open in the foreground. Wake is offline; speech may use networks. Uses battery.';

  @override
  String get hands_free_error_action =>
      'Check microphone permission, speech service, reply voice and connection, then press Stop and Start to retry. Nothing is resent.';

  @override
  String get hands_free_disclosure =>
      'Wake detection runs offline on the CPU. Android speech recognition, the selected reply voice and gateway may use networks. Listening uses battery and false activations are possible. Stops when this chat is covered, closed or no longer foreground; reopening never restarts it. Manual dictation stays an editable draft.';

  @override
  String get hands_free_ready_cue =>
      'Say “Hey Hermes”, wait for “Ready — speak now”, then speak. No same-breath capture or pre-roll. If permission setup leaves the app, press Start again after granting it.';

  @override
  String get hands_free_settings_title => 'Hands-free voice';

  @override
  String get hands_free_settings_subtitle =>
      'Show the “Hey Hermes” start control in chats. Turning it off stops any running hands-free session.';

  @override
  String get hands_free_timing_limit =>
      'The follow-up window is a maximum, not a minimum. Android may stop earlier. Silence returns to local wake listening without repeated recognition restarts.';

  @override
  String get hands_free_followup_off =>
      'Follow-up off — say Hey Hermes for each prompt';

  @override
  String get hands_free_start_blocked =>
      'Start requires an empty draft, no attachments, an idle connected chat and spoken replies enabled. Finish any manual voice action first.';

  @override
  String get hands_free_setup_complete =>
      'Microphone setup finished. Press Start again.';

  @override
  String message_time_recorded(String time) {
    return 'Recorded by server: $time (local time)';
  }

  @override
  String message_time_sent(String time) {
    return 'Send observed on this device: $time (local time)';
  }

  @override
  String message_time_received(String time) {
    return 'First received on this device: $time (local time)';
  }

  @override
  String get stop_and_send => 'Stop and send';

  @override
  String get message_queued_for_running_turn =>
      'Message queued for the current run.';

  @override
  String get running_message_not_accepted =>
      'Hermes could not accept this message. Your draft was kept; stop the response or wait, then send again.';

  @override
  String get running_message_delivery_unknown =>
      'Message delivery could not be confirmed. Your draft was kept. Check the chat before retrying.';

  @override
  String get attachment_tap_to_preview => 'Tap to preview';

  @override
  String get attachment_save => 'Save';

  @override
  String get attachment_share => 'Share';

  @override
  String get attachment_saved => 'File saved';

  @override
  String get attachment_save_cancelled => 'Save cancelled';

  @override
  String get attachment_save_failed =>
      'Could not save this file. Please try again.';

  @override
  String get attachment_share_failed =>
      'Could not share this file. Please try again.';

  @override
  String get attachment_download_failed =>
      'Could not load this file. Check the connection and try again.';

  @override
  String get attachment_no_inline_preview =>
      'No inline preview is available for this file type. Save or share the original file to open it in another app.';

  @override
  String get attachment_image_failed =>
      'This image could not be decoded. You can still save or share the original file.';

  @override
  String get attachment_text_truncated =>
      'Preview shortened. Save or share the file to read all of it.';

  @override
  String get attachment_text_unavailable =>
      'This file could not be displayed as text. Save or share the original file.';

  @override
  String get attachment_pdf_failed =>
      'This PDF could not be previewed. Save or share the original file.';

  @override
  String get attachment_pdf_unavailable =>
      'PDF previews aren\'t available on this platform. You can still save or share this file.';

  @override
  String attachment_pdf_page(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String get attachment_previous_page => 'Previous page';

  @override
  String get attachment_next_page => 'Next page';

  @override
  String get attachment_loading => 'Loading preview…';

  @override
  String get attachment_document_text_notice =>
      'Text preview. Layout, images and formatting may differ from the original.';

  @override
  String get attachment_document_failed =>
      'This document could not be previewed. Save or share the original file.';

  @override
  String get attachment_document_empty =>
      'No readable text was found in this document.';

  @override
  String get attachment_video_failed =>
      'This video could not be played. Its format or codec may not be supported. Save or share the original file.';

  @override
  String get attachment_video_play => 'Play';

  @override
  String get attachment_video_pause => 'Pause';

  @override
  String get attachment_video_mute => 'Mute';

  @override
  String get attachment_video_unmute => 'Unmute';

  @override
  String get attachment_video_seek => 'Video position';

  @override
  String get attachment_close => 'Close preview';

  @override
  String get attachment_retry => 'Retry';

  @override
  String get saved_history_heading => 'Saved history';

  @override
  String get received_output_heading =>
      'Received output — match to saved history unconfirmed';

  @override
  String get received_output_details => 'About received output';

  @override
  String get received_output_explanation =>
      'This may also appear in saved history. The app cannot confirm a match.';

  @override
  String get local_prompt_context => 'Local prompt context';

  @override
  String get received_output_badge => 'Received · match unconfirmed';

  @override
  String get received_output_lifetime =>
      'Received output is kept temporarily in this app session and may be shortened or removed as limits are reached. It may not be available after the app or connection is closed.';

  @override
  String get theme_palette => 'Colour theme';

  @override
  String get theme_palette_gold => 'Gold';

  @override
  String get theme_palette_purple => 'Purple';

  @override
  String get theme_palette_orange => 'Orange';

  @override
  String get theme_palette_green => 'Green';

  @override
  String get theme_palette_blue => 'Blue';

  @override
  String get theme_palette_red => 'Red';

  @override
  String get theme_palette_teal => 'Teal';

  @override
  String get theme_palette_pink => 'Pink';

  @override
  String get theme_palette_indigo => 'Indigo';

  @override
  String get theme_palette_cyan => 'Cyan';

  @override
  String get assets_recent_subtitle =>
      'Find files shared by Hermes in saved chats';

  @override
  String get assets_scope_notice =>
      'Generated files explicitly shared by Hermes in saved replies. This is a partial view of chat history, not a complete file or attachment catalogue. Referenced files may no longer exist.';

  @override
  String get assets_download_limit =>
      'Files are loaded only when tapped. Previews and downloads are limited to 25 MiB each; use the dashboard for larger files.';

  @override
  String get assets_search_hint => 'Search found files or source chats';

  @override
  String get assets_all => 'All';

  @override
  String get assets_images => 'Images';

  @override
  String get assets_audio => 'Audio';

  @override
  String get assets_video => 'Video';

  @override
  String get assets_documents => 'Documents and other files';

  @override
  String get assets_empty => 'No assets found in scanned messages';

  @override
  String get assets_empty_detail =>
      'Scan more chats or older messages to look further back. Ordinary attachments and unlinked files are not indexed here.';

  @override
  String get assets_no_matches => 'No matching assets';

  @override
  String get assets_load_more_chats => 'Scan more chats';

  @override
  String get assets_load_older_messages => 'Scan older messages';

  @override
  String get assets_load_failed =>
      'Some history could not be read. Results are incomplete. Check the dashboard connection and retry.';

  @override
  String get assets_retry_failed => 'Retry failed history reads';

  @override
  String get assets_partial =>
      'The server reported incomplete history. Refresh after checking the dashboard.';

  @override
  String assets_scan_summary(int files, int chats) {
    return '$files file references found across $chats scanned chats';
  }

  @override
  String assets_open_chat(String title) {
    return 'Open chat: $title';
  }

  @override
  String get assets_file_too_large =>
      'This file exceeds the download limit. Open the dashboard to download it.';

  @override
  String get a_one_off_question_archives_itself_after_72_hours_anything =>
      'A one-off question. Archives itself after 72 hours; anything worth keeping is still remembered.';

  @override
  String get archive_chat => 'Archive chat';

  @override
  String get unarchive_chat => 'Unarchive chat';

  @override
  String get chat_archived => 'Chat archived';

  @override
  String get chat_unarchived => 'Chat unarchived';

  @override
  String could_not_update_chat_archive(Object error) {
    return 'Could not update chat archive: $error';
  }

  @override
  String get quick_chat_description => 'A one-off question.';

  @override
  String get ai_full_text => 'AI + full-text';

  @override
  String get ai_search_model => 'AI search model';

  @override
  String ai_searched_for(Object aiRewrittenQuery) {
    return 'AI searched for: $aiRewrittenQuery';
  }

  @override
  String get ai_assisted_filing => 'AI-assisted filing';

  @override
  String get api_key => 'API Key';

  @override
  String get api_server_key_from_hermes_env =>
      'API_SERVER_KEY from ~/.hermes/.env';

  @override
  String get active => 'Active';

  @override
  String get activity => 'Activity';

  @override
  String get activity_reads_the_durable_turn_journal_to_know_what_hermes =>
      'Activity reads the durable turn journal to know what Hermes is doing. Check that the gateway is reachable, then try again.';

  @override
  String get add => 'Add';

  @override
  String get add_connection => 'Add Connection';

  @override
  String get add_cron_job => 'Add Cron Job';

  @override
  String get add_gateway_connection => 'Add Gateway Connection';

  @override
  String get add_and_update_connections_from_the_backup_keep_the_rest =>
      'Add and update connections from the backup, keep the rest.';

  @override
  String get add_attachment => 'Add attachment';

  @override
  String get add_new_cron_job => 'Add new cron job';

  @override
  String get add_to_chat => 'Add to chat';

  @override
  String get all_chats => 'All chats';

  @override
  String get all_stored_message_content => 'All stored message content';

  @override
  String get allow_for_this_session => 'Allow for this session';

  @override
  String get allow_matching_commands_until_this_hermes_session_ends =>
      'Allow matching commands until this Hermes session ends.';

  @override
  String get allow_folder_until_sandbox_off =>
      'Allow this folder until the sandbox is switched off.';

  @override
  String get allow_once => 'Allow once';

  @override
  String get allow_website_until_sandbox_off =>
      'Allow this website until the sandbox is switched off.';

  @override
  String get always_allow => 'Always allow';

  @override
  String get apply_to_this_chat => 'Apply to this chat';

  @override
  String get approval_needed => 'Approval needed';

  @override
  String get approval_needed_description =>
      'A command is waiting for your approval or denial.';

  @override
  String get approve => 'Approve';

  @override
  String get archive => 'Archive';

  @override
  String get archive_project => 'Archive project';

  @override
  String archive_2(Object projectName) {
    return 'Archive $projectName?';
  }

  @override
  String archive_3(Object name) {
    return 'Archive $name?';
  }

  @override
  String get archived => 'Archived';

  @override
  String get archived_conversations_appear_here =>
      'Only archived conversations appear here. Older chats remain in All chats.';

  @override
  String get archived_quick_chats => 'Archived quick chats';

  @override
  String get artifacts_attachments_and_generated_media =>
      'Artifacts, attachments, and generated media';

  @override
  String get ask_ai_to_find_a_conversation => 'Ask AI to find a conversation';

  @override
  String get assets => 'Assets';

  @override
  String get assets_need_a_server_authoritative_assets_index_in_the_hermes =>
      'Assets need a server-authoritative Assets index in the Hermes Gateway before they can be shown per project.';

  @override
  String get assets_unavailable => 'Assets unavailable';

  @override
  String get attach_image_or_file => 'Attach image or file';

  @override
  String get attachment_drafts => 'Attachment drafts';

  @override
  String get recover_text_draft => 'Recover a text draft';

  @override
  String get undo_draft_recovery => 'Undo';

  @override
  String get draft_session_exists =>
      'This chat still exists. Open it to continue your draft.';

  @override
  String get draft_recovery_unavailable =>
      'Could not verify this draft. Nothing was changed.';

  @override
  String attachment_of(Object index, Object total) {
    return 'Attachment $index of $total';
  }

  @override
  String get auto_device_default => 'Auto (device default)';

  @override
  String get agent => 'Agent';

  @override
  String get autonomous_agents => 'Autonomous agents';

  @override
  String get background_recovery_unavailable_legacy_transport =>
      'Background recovery unavailable — legacy transport';

  @override
  String get background_task_completed => 'Background task complete';

  @override
  String get background_task_completed_description =>
      'A background terminal command finished.';

  @override
  String get backup_restore => 'Backup & restore';

  @override
  String backup_exported(Object destination) {
    return 'Backup exported — $destination';
  }

  @override
  String get base_url => 'Base URL';

  @override
  String get binary_preview_is_unavailable_download_the_file_to_open_it =>
      'Binary preview is unavailable. Download the file to open it.';

  @override
  String get branch => 'Branch';

  @override
  String get branch_chat => 'Branch chat';

  @override
  String get branch_created_in_hermes_history =>
      'Branch created in Hermes history.';

  @override
  String get browse_and_manage_your_hermes_agent_sessions_from_your_phone =>
      'Browse and manage your Hermes Agent sessions from your phone. Connects to a Hermes dashboard running on your local network.';

  @override
  String get browse_server_files => 'Browse server files';

  @override
  String get browse_the_miniserver_folders_behind_your_projects =>
      'Browse the miniserver folders behind your projects';

  @override
  String get cancel => 'Cancel';

  @override
  String get cancel_voice_input => 'Cancel voice input';

  @override
  String cannot_reach(Object host, Object port) {
    return 'Cannot reach $host:$port.';
  }

  @override
  String cannot_reach_check_the_host_and_port(Object host, Object port) {
    return 'Cannot reach $host:$port. Check the host and port.';
  }

  @override
  String get change_ai_search_model => 'Change AI search model';

  @override
  String changes_the_default_for_use_the_selector_in_a_chat(Object label) {
    return 'Changes the default for $label. Use the selector in a chat to override only that conversation.';
  }

  @override
  String get chat_actions => 'Chat actions';

  @override
  String get chats => 'Chats';

  @override
  String get chats_from_this_gateway_are_not_grouped_yet_grouping_stays =>
      'Chats from this gateway are not grouped yet. Grouping stays on this phone until the gateway can host projects.';

  @override
  String chats_from_this_gateway_are_not_grouped_yet_grouping_stays_desktop(
    String device,
  ) {
    return 'Chats from this gateway are not grouped yet. Grouping stays on this $device until the gateway can host projects.';
  }

  @override
  String get chats_in_this_project_will_show_their_state_and_last =>
      'Chats in this project will show their state and last activity here.';

  @override
  String get chats_that_are_not_assigned_to_a_project =>
      'Chats that are not assigned to a Project';

  @override
  String get chats_you_start_in_this_project_will_appear_here_on =>
      'Chats you start in this project will appear here, on every device signed in to this Hermes.';

  @override
  String get check_that_the_gateway_is_running_and_reachable_then_try =>
      'Check that the gateway is running and reachable, then try again.';

  @override
  String get check_the_dashboard_connection_and_try_again =>
      'Check the Dashboard connection and try again.';

  @override
  String get check_the_connection_and_try_again =>
      'Check the connection and try again.';

  @override
  String get choose_a_small_model_to_rewrite_queries =>
      'Choose a small model to rewrite queries';

  @override
  String get choose_an_ai_search_model_before_using_ai_search =>
      'Choose an AI search model before using AI search.';

  @override
  String get choose_an_active_project_next => 'Choose an active Project next';

  @override
  String get choose_chat_model => 'Choose chat model';

  @override
  String get choose_files => 'Choose files';

  @override
  String get choose_image => 'Choose image';

  @override
  String get choose_images => 'Choose images';

  @override
  String get choose_its_destination_space => 'Choose its destination space';

  @override
  String get clear_search => 'Clear search';

  @override
  String get close => 'Close';

  @override
  String get code_copied => 'Code copied';

  @override
  String get code_format => 'Code';

  @override
  String get coming_next => 'Coming next';

  @override
  String get command => 'Command';

  @override
  String get command_palette => 'Command palette';

  @override
  String get command_palette_hint => 'Type a command';

  @override
  String get command_palette_no_results => 'No commands found';

  @override
  String get command_palette_new_chat => 'New chat';

  @override
  String get command_palette_search_chats => 'Search chats';

  @override
  String get command_palette_toggle_theme => 'Toggle theme';

  @override
  String get command_palette_copy_last_code => 'Copy last code block';

  @override
  String get command_line_chats => 'Command-line chats';

  @override
  String get compatibility_mode => 'Compatibility mode';

  @override
  String get configure_a_valid_desktop_gateway_url_before_attaching_files =>
      'Configure a valid Desktop Gateway URL before attaching files.';

  @override
  String get confirm_always_allow => 'Confirm always allow';

  @override
  String get confirm_passphrase => 'Confirm passphrase';

  @override
  String connecting_to(Object baseUrl) {
    return 'Connecting to $baseUrl...';
  }

  @override
  String get connection_issue => 'Connection issue';

  @override
  String
  get connection_switched_the_running_reply_continues_on_the_server_and =>
      'Connection switched — the running reply continues on the server and will reattach automatically.';

  @override
  String get connection_appearance_and_device_preferences =>
      'Connection, appearance, and device preferences';

  @override
  String context_tokens(Object effectiveContextLength) {
    return 'Context: $effectiveContextLength tokens';
  }

  @override
  String get continue_label => 'Continue';

  @override
  String get continue_working => 'Continue working';

  @override
  String get conversations_in_this_project => 'Conversations in this project';

  @override
  String get copy_code => 'Copy code';

  @override
  String get copy_message => 'Copy message';

  @override
  String could_not_branch_chat(Object error) {
    return 'Could not branch chat: $error';
  }

  @override
  String could_not_delete_session(Object error) {
    return 'Could not delete session: $error';
  }

  @override
  String could_not_deny_the_command(Object error) {
    return 'Could not deny the command: $error';
  }

  @override
  String could_not_load_ai_search_models(Object error) {
    return 'Could not load AI search models: $error';
  }

  @override
  String get could_not_load_conversations => 'Could not load conversations';

  @override
  String get could_not_load_files => 'Could not load files';

  @override
  String could_not_load_models_for_this_profile(Object error) {
    return 'Could not load models for this profile: $error';
  }

  @override
  String could_not_load_more_chats(Object error) {
    return 'Could not load more chats: $error';
  }

  @override
  String get could_not_open_link => 'Could not open this link.';

  @override
  String get could_not_open_the_hermes_dashboard =>
      'Could not open the Hermes dashboard.';

  @override
  String get could_not_open_this_project => 'Could not open this project';

  @override
  String get could_not_preview_file => 'Could not preview file';

  @override
  String get could_not_reach_hermes => 'Could not reach Hermes';

  @override
  String could_not_reach_authenticate_the_dashboard_at_check_the_port(
    Object dashboardPort,
    Object host,
  ) {
    return 'Could not reach/authenticate the dashboard at $host:$dashboardPort. Check the port and credentials.';
  }

  @override
  String get could_not_read_activity => 'Could not read activity';

  @override
  String could_not_rename_chat(Object error) {
    return 'Could not rename chat: $error';
  }

  @override
  String could_not_send_the_approval(Object error) {
    return 'Could not send the approval: $error';
  }

  @override
  String get could_not_skip_the_hermes_question =>
      'Could not skip the Hermes question.';

  @override
  String could_not_the_project(Object action, Object error) {
    return 'Could not $action the project: $error';
  }

  @override
  String get couldn_t_delete_project => 'Couldn’t delete project';

  @override
  String couldn_t_load_runs(Object error) {
    return 'Couldn’t load runs: $error';
  }

  @override
  String get couldn_t_move_conversation => 'Couldn’t move conversation';

  @override
  String couldn_t_move_to(Object label, Object reason) {
    return 'Couldn’t move to $label: $reason';
  }

  @override
  String get couldn_t_prepare_the_shared_files =>
      'Couldn’t prepare the shared files.';

  @override
  String get couldn_t_promote_conversation => 'Couldn’t promote conversation';

  @override
  String couldn_t_project(Object action) {
    return 'Couldn’t $action project';
  }

  @override
  String get create => 'Create';

  @override
  String get create_a_project => 'Create a project';

  @override
  String get create_a_project_first_then_chats_can_live_inside_it =>
      'Create a project first, then chats can live inside it.';

  @override
  String get create_a_space_to_separate_related_conversations =>
      'Create a space to separate related conversations.';

  @override
  String get create_branch => 'Create branch';

  @override
  String get credit_notifications => 'Credit notifications';

  @override
  String get credit_notifications_description =>
      'Credit usage was stopped or restored.';

  @override
  String get cron => 'Cron';

  @override
  String get crons => 'Crons';

  @override
  String get cron_conversations_empty =>
      'Conversations from scheduled jobs appear here, including older runs.';

  @override
  String get search_cron_conversations => 'Search cron conversations';

  @override
  String get cron_jobs => 'Cron Jobs';

  @override
  String cron_schedule_timezone(Object zone) {
    return 'Schedule timezone: $zone';
  }

  @override
  String get crons_upcoming => 'Upcoming';

  @override
  String get crons_history => 'History';

  @override
  String cron_time_with_zone(Object time, Object zone) {
    return '$time ($zone)';
  }

  @override
  String cron_time_zone_unknown(Object time) {
    return '$time (timezone unknown)';
  }

  @override
  String get cron_no_next_run => 'No next run scheduled';

  @override
  String get cron_status_scheduled => 'Scheduled';

  @override
  String get cron_status_paused => 'Paused';

  @override
  String cron_delivers_to(Object target) {
    return 'Delivers to $target';
  }

  @override
  String get cron_upcoming_empty_title => 'No scheduled jobs';

  @override
  String get cron_upcoming_empty_message =>
      'Nothing is scheduled to run. Create a job in Cron Jobs, or ask the agent to schedule one.';

  @override
  String get cron_upcoming_unavailable => 'Scheduled jobs unavailable';

  @override
  String get cron_upcoming_needs_dashboard =>
      'Scheduled jobs need a Dashboard connection. This address does not expose the cron schedule. Check the Dashboard address and host support.';

  @override
  String get cron_upcoming_needs_dashboard_auth =>
      'Scheduled jobs need Dashboard authentication. Add this connection’s dashboard username and password, or enable proxied mode.';

  @override
  String get cron_upcoming_dashboard_unreachable =>
      'The Dashboard could not be reached. Check the host, dashboard port and network, then retry.';

  @override
  String get cron_upcoming_load_failed =>
      'The scheduled jobs could not be read. Check the Dashboard connection, then retry.';

  @override
  String get cron_upcoming_refresh_failed =>
      'Could not refresh the schedule. Showing the last successful read.';

  @override
  String get cron_job_added => 'Cron job added';

  @override
  String get cron_job_updated => 'Cron job updated';

  @override
  String get cron_run => 'Cron run';

  @override
  String get cross_device_ordering_and_reversible_bulk_organization =>
      'Cross-device ordering and reversible bulk organization';

  @override
  String get current_profile_default => 'Current profile default';

  @override
  String get custom_proxy_and_dashboard_details =>
      'Custom proxy and dashboard details';

  @override
  String get dark => 'Dark';

  @override
  String get dashboard_proxy_settings => 'Dashboard / Proxy Settings';

  @override
  String get dashboard_password_optional => 'Dashboard Password (optional)';

  @override
  String get dashboard_port => 'Dashboard Port';

  @override
  String get dashboard_username_optional => 'Dashboard Username (optional)';

  @override
  String get dashboard_behind_proxy => 'Dashboard behind proxy';

  @override
  String get dashboard_path_prefix => 'Dashboard path prefix';

  @override
  String delegated_task(Object goal) {
    return 'Delegated task: $goal';
  }

  @override
  String get delete => 'Delete';

  @override
  String delete_2(Object name) {
    return 'Delete \"$name\"?';
  }

  @override
  String delete_from_the_remote_hermes_history_this_cannot_be_undone(
    Object title,
  ) {
    return 'Delete \"$title\" from the remote Hermes history? This cannot be undone.';
  }

  @override
  String get delete_cron_job => 'Delete Cron Job';

  @override
  String get delete_connections_that_are_not_in_the_backup =>
      'Delete connections that are not in the backup.';

  @override
  String delete_failed(Object error) {
    return 'Delete failed: $error';
  }

  @override
  String get delete_project => 'Delete project';

  @override
  String get delete_session => 'Delete session?';

  @override
  String delete_3(Object projectName) {
    return 'Delete $projectName?';
  }

  @override
  String deleted(Object name) {
    return 'Deleted \"$name\"';
  }

  @override
  String get delivery_is_uncertain_recovering_without_resending =>
      'Delivery is uncertain; recovering without resending…';

  @override
  String get desktop_gateway_url_optional => 'Desktop Gateway URL (optional)';

  @override
  String get desktop_gateway_is_not_configured_for_this_connection =>
      'Desktop Gateway is not configured for this connection.';

  @override
  String get desktop_app => 'Desktop app';

  @override
  String get developer_tool_calls => 'Developer tool calls';

  @override
  String get discord_chats => 'Discord chats';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get do_not_run_this_command => 'Do not run this command.';

  @override
  String get documents_archives_audio_video_or_data =>
      'Documents, archives, audio, video, or data';

  @override
  String get download => 'Download';

  @override
  String download_failed(Object error) {
    return 'Download failed: $error';
  }

  @override
  String get durable_facts_hermes_keeps_about_you =>
      'Durable facts Hermes keeps about you';

  @override
  String get durable_work_inside_one_of_your_projects_shared_with_desktop =>
      'Durable work inside one of your projects, shared with Desktop.';

  @override
  String get edit => 'Edit';

  @override
  String get edit_connection => 'Edit Connection';

  @override
  String get edit_cron_job => 'Edit Cron Job';

  @override
  String get edit_gateway_connection => 'Edit Gateway Connection';

  @override
  String get edit_and_resend => 'Edit and resend';

  @override
  String get enable_notifications => 'Enable notifications';

  @override
  String get enable_notifications_description =>
      'Turning this off disables every notification below.';

  @override
  String get enables_file_attachments_through_the_desktop_remote_gateway =>
      'Enables file attachments through the Desktop remote gateway.';

  @override
  String get enter_a_name => 'Enter a name';

  @override
  String get enter_a_passphrase => 'Enter a passphrase.';

  @override
  String get enter_the_passphrase_for_this_backup =>
      'Enter the passphrase for this backup.';

  @override
  String get every_conversation_is_already_assigned_to_a_project =>
      'Every conversation is already assigned to a Project.';

  @override
  String get everything_not_yet_native_in_the_authenticated_web_dashboard =>
      'Everything not yet native, in the authenticated web dashboard';

  @override
  String get explain_the_attached_content_clearly =>
      'Explain the attached content clearly.';

  @override
  String explain_this_content_clearly(Object text) {
    return 'Explain this content clearly:\n\n$text';
  }

  @override
  String
  get explicit_choices_adjust_android_accessibility_text_size_system_leaves_it =>
      'Explicit choices adjust Android accessibility text size; System leaves it unchanged.';

  @override
  String get export_label => 'Export';

  @override
  String get export_share => 'Export / share';

  @override
  String get external_api_clients => 'External API clients';

  @override
  String get extra_high => 'Extra High';

  @override
  String get extract_tasks => 'Extract tasks';

  @override
  String
  get extract_the_decisions_deadlines_owners_and_actionable_action_items_from =>
      'Extract the decisions, deadlines, owners, and actionable action items from the attached content.';

  @override
  String
  extract_the_decisions_deadlines_owners_and_actionable_action_items_from_2(
    Object text,
  ) {
    return 'Extract the decisions, deadlines, owners, and actionable action items from this content:\n\n$text';
  }

  @override
  String failed_to_add_job(Object error) {
    return 'Failed to add job: $error';
  }

  @override
  String get failed_to_load_cron_jobs => 'Failed to load cron jobs';

  @override
  String get failed_to_load_memory => 'Failed to load memory';

  @override
  String get failed_to_load_messages => 'Failed to load messages';

  @override
  String get failed_to_load_settings => 'Failed to load settings';

  @override
  String get failed_to_load_skills => 'Failed to load skills';

  @override
  String failed_to_update_job(Object error) {
    return 'Failed to update job: $error';
  }

  @override
  String failed(Object error) {
    return 'Failed: $error';
  }

  @override
  String get file_attached_document_catalog_registration_is_pending =>
      'File attached; document catalog registration is pending.';

  @override
  String get file_reference_added_to_chat => 'File reference added to chat';

  @override
  String get files => 'Files';

  @override
  String get fill_from_document => 'Fill from document';

  @override
  String get folder_is_empty => 'Folder is empty';

  @override
  String get folders => 'Folders';

  @override
  String get full_text => 'Full-text';

  @override
  String get gateway_api_access => 'Gateway API access';

  @override
  String get gateway_connected_but_the_dashboard_could_not_be_reached_or =>
      'Gateway connected, but the dashboard could not be reached or authenticated. Check the dashboard details, or clear them to skip.';

  @override
  String get gateway_path_prefix => 'Gateway path prefix';

  @override
  String get go_to_end => 'Go to end';

  @override
  String get hermes_agent => 'Ares - formerly Hermes Android';

  @override
  String get hermes_agent_for_android => 'Ares - formerly Hermes Android';

  @override
  String get hermes_could_not_accept_the_answer_please_try_again =>
      'Hermes could not accept the answer. Please try again.';

  @override
  String get hermes_could_not_load_your_saved_connections =>
      'Hermes could not load your saved connections';

  @override
  String get hermes_did_not_accept_the_response_please_try_again =>
      'Hermes did not accept the response. Please try again.';

  @override
  String get hermes_is_responding => 'Hermes is responding…';

  @override
  String get hermes_is_waiting_for_input => 'Hermes is waiting for input…';

  @override
  String get hermes_keeps_android_accessibility_text_scaling_active =>
      'Ares keeps Android accessibility text scaling active.';

  @override
  String get hermes_needs_your_input => 'Hermes needs your input';

  @override
  String get hermes_profile_optional => 'Hermes profile (optional)';

  @override
  String get hermes_profile_must_be_a_plain_profile_name_such_as =>
      'Hermes profile must be a plain profile name such as \"sol\", not a path.';

  @override
  String get hermes_reasoning_details => 'Hermes reasoning details';

  @override
  String hermes_recovery_is_unavailable(Object error) {
    return 'Hermes recovery is unavailable: $error';
  }

  @override
  String get hermes_stopped_recovery_safely_no_prompt_was_resent =>
      'Hermes stopped recovery safely. No prompt was resent.';

  @override
  String get hide_passphrase => 'Hide passphrase';

  @override
  String get home_needs_your_recent_chats_to_know_what_deserves_your =>
      'Home needs your recent chats to know what deserves your attention. Check that the gateway is reachable, then try again.';

  @override
  String get host => 'Host';

  @override
  String get image_selection_was_interrupted_try_again =>
      'Image selection was interrupted. Try again.';

  @override
  String get import_label => 'Import';

  @override
  String get inbox => 'Inbox';

  @override
  String get inbox_is_clear => 'Inbox is clear';

  @override
  String get input_needed => 'Input needed';

  @override
  String get input_needed_description =>
      'Hermes asked a question or needs a password or secret.';

  @override
  String get insert_a_remote_file_reference =>
      'Insert a remote @file reference';

  @override
  String get invalid_port_number => 'Invalid port number.';

  @override
  String get job_paused => 'Job paused';

  @override
  String get job_resumed => 'Job resumed';

  @override
  String get job_triggered => 'Job triggered';

  @override
  String get label => 'Label';

  @override
  String last_activity(Object day, Object month, Object year) {
    return 'Last activity $day/$month/$year';
  }

  @override
  String last(Object lastRun) {
    return 'Last: $lastRun';
  }

  @override
  String get leave_blank_for_default_8642_443_with_https =>
      'Leave blank for default (8642; 443 with https)';

  @override
  String get leave_blank_for_default_9119 => 'Leave blank for default (9119)';

  @override
  String get light => 'Light';

  @override
  String listening(Object elapsed) {
    return 'Listening • $elapsed';
  }

  @override
  String listening_elapsed(Object elapsed) {
    return 'Listening, elapsed $elapsed';
  }

  @override
  String get load_more => 'Load more…';

  @override
  String get loading => 'Loading';

  @override
  String get location => 'Location';

  @override
  String get make_sure_the_gateway_api_server_is_running_hermes_gateway =>
      'Make sure the Gateway API Server is running\n(hermes gateway status)';

  @override
  String matches(Object assigned, Object name) {
    return 'Matches $name · $assigned';
  }

  @override
  String get memory => 'Memory';

  @override
  String get memory_about_you => 'About you';

  @override
  String get memory_agent_notes => 'Agent notes';

  @override
  String get memory_builtin_scope =>
      'Saved facts from this profile’s USER.md and MEMORY.md. External memory providers (including MemPalace) are not shown here.';

  @override
  String get memory_read_only =>
      'Read-only. Ask Hermes in chat to correct or forget a fact.';

  @override
  String get memory_unavailable =>
      'This gateway or profile cannot provide saved memory facts. Check the selected profile and update Hermes if needed.';

  @override
  String get memory_load_error =>
      'Check your dashboard connection and authentication, then try again.';

  @override
  String get memory_read_full_fact => 'Read full fact';

  @override
  String get memory_full_fact_requires_update =>
      'Full facts require a newer Hermes gateway. Update Hermes and refresh.';

  @override
  String get memory_fact_detail_error =>
      'The full fact could not be loaded. It may have changed; refresh the list and try again.';

  @override
  String get memory_entries_are_cross_session_facts_the_agent_remembers_they =>
      'Saved facts will appear here after Hermes remembers them.';

  @override
  String get merge => 'Merge';

  @override
  String get message => 'Message';

  @override
  String get message_hermes => 'Message Hermes…';

  @override
  String get message_actions => 'Message actions';

  @override
  String get message_copied => 'Message copied';

  @override
  String get migrating => 'Migrating…';

  @override
  String get migration_complete => 'Migration complete';

  @override
  String get migration_failed_local_spaces_were_kept_unchanged =>
      'Migration failed. Local Spaces were kept unchanged.';

  @override
  String get migration_incomplete => 'Migration incomplete';

  @override
  String get migration_preview => 'Migration preview';

  @override
  String get model => 'Model';

  @override
  String get model_and_thinking_for_this_chat =>
      'Model and thinking for this chat';

  @override
  String model_was_not_changed(Object error) {
    return 'Model was not changed: $error';
  }

  @override
  String get move_attachment_next => 'Move attachment next';

  @override
  String get move_attachment_previous => 'Move attachment previous';

  @override
  String get move_chat => 'Move chat';

  @override
  String get move_conversation => 'Move conversation';

  @override
  String get move_to_project => 'Move to project';

  @override
  String get move_to_space => 'Move to space';

  @override
  String get moved_to_a_project => 'Moved to a Project';

  @override
  String moved_to(Object label) {
    return 'Moved to $label';
  }

  @override
  String get name => 'Name';

  @override
  String get name_prompt_and_schedule_are_required =>
      'Name, prompt, and schedule are required';

  @override
  String get nav_activity => 'Activity';

  @override
  String get nav_projects => 'Projects';

  @override
  String get needs_a_correction_aware_filing_contract_in_the_hermes_gateway =>
      'Needs a correction-aware filing contract in the Hermes Gateway.';

  @override
  String get needs_a_reachable_hermes_dashboard_check_the_host_port_and =>
      'Needs a reachable Hermes dashboard. Check the host, port, and credentials of this connection.';

  @override
  String get needs_a_server_authoritative_assets_index_in_the_hermes_gateway =>
      'Needs a server-authoritative Assets index in the Hermes Gateway.';

  @override
  String get needs_durable_pin_ordering_batch_mutation_and_undo_contracts_in =>
      'Needs durable pin ordering, batch mutation, and undo contracts in the Hermes Gateway.';

  @override
  String get needs_you => 'Needs you';

  @override
  String get new_label => 'New';

  @override
  String get new_chat => 'New Chat';

  @override
  String get new_chat_2 => 'New chat';

  @override
  String new_chat_3(Object projectName) {
    return 'New chat · $projectName';
  }

  @override
  String get new_project => 'New project';

  @override
  String get new_space => 'New space';

  @override
  String next(Object nextRun) {
    return 'Next: $nextRun';
  }

  @override
  String get nginx_injects_auth_app_sends_clean_requests =>
      'Nginx injects auth — app sends clean requests';

  @override
  String get no_tts_voices_found_ninstall_google_text_to_speech_and =>
      'No TTS voices found.\nInstall Google Text-to-Speech and download voice data.';

  @override
  String get no_active_projects_on_this_gateway =>
      'No active Projects on this Gateway';

  @override
  String get no_activity_yet => 'No activity yet';

  @override
  String get no_chat_is_blocked_running_or_waiting_to_be_resumed =>
      'No chat is blocked, running, or waiting to be resumed. Start a new one whenever you are ready.';

  @override
  String no_chats_in_this_project_match(Object searchQuery) {
    return 'No chats in this project match “$searchQuery”.';
  }

  @override
  String get no_chats_in_this_space_yet_tap_to_start_one =>
      'No chats in this space yet. Tap + to start one.';

  @override
  String get no_chats_yet => 'No chats yet';

  @override
  String get no_connections => 'No connections';

  @override
  String get no_conversation_matches_this_view =>
      'No conversation matches this view.';

  @override
  String get no_cron_jobs => 'No cron jobs';

  @override
  String get no_folders_yet => 'No folders yet';

  @override
  String get no_local_spaces_were_found_for_this_connection_so_projects =>
      'No local spaces were found for this connection, so Projects are already the only organization in use here.';

  @override
  String get no_matches => 'No matches';

  @override
  String get no_memory_entries => 'No memory entries';

  @override
  String get no_message_content_matches => 'No message-content matches';

  @override
  String get no_new_messages => 'No new messages';

  @override
  String get no_projects_yet => 'No projects yet';

  @override
  String get no_runs_yet => 'No runs yet.';

  @override
  String no_server_project_matches_this_name(Object assigned) {
    return 'No server project matches this name · $assigned';
  }

  @override
  String get no_sessions_yet => 'No sessions yet';

  @override
  String get no_skills_found => 'No skills found';

  @override
  String get no_spaces_on_this_device => 'No spaces on this device';

  @override
  String get no_text_shared => 'No text shared';

  @override
  String get no_turn_is_blocked_in_flight_or_recently_finished_work =>
      'No turn is blocked, in flight, or recently finished. Work you start will show up here.';

  @override
  String get no_turn_needs_your_input_or_has_failed =>
      'No turn needs your input or has failed.';

  @override
  String get no_unassigned_chats => 'No unassigned chats.';

  @override
  String get nothing_changed_in_the_last_seven_days =>
      'Nothing changed in the last seven days.';

  @override
  String get nothing_has_moved_yet_this_is_only_what_a_migration =>
      'Nothing has moved yet — this is only what a migration would do.';

  @override
  String get nothing_here => 'Nothing here';

  @override
  String get nothing_is_running => 'Nothing is running';

  @override
  String get nothing_needs_you => 'Nothing needs you';

  @override
  String get nothing_to_migrate => 'Nothing to migrate';

  @override
  String get notifications => 'Notifications';

  @override
  String get windows_notifications_blocked =>
      'Notifications are unavailable. Use the installed Ares app and check Settings → System → Notifications in Windows.';

  @override
  String get windows_notification_diagnostics =>
      'What Ares submitted to Windows';

  @override
  String get chat_activity_share => 'Share chat activity';

  @override
  String get chat_activity_share_hint =>
      'Tell a compatible connected gateway when you are using this chat, so its phone notification plugin can avoid duplicate alerts. No keys or message text are sent.';

  @override
  String get completion_sound => 'Completion sound';

  @override
  String get completion_sound_system => 'System default';

  @override
  String get completion_sound_mail => 'Mail';

  @override
  String get completion_sound_reminder => 'Reminder';

  @override
  String get completion_sound_silent => 'Silent';

  @override
  String get completion_sound_scope =>
      'Plays for finished replies, the test notification and inside the app. Approvals and other alerts keep their usual sound.';

  @override
  String get completion_sound_scope_android =>
      'Plays for finished replies, the test notification and inside the app. Approvals, other alerts, background notifications from the server and Android Auto messages keep their usual sound.';

  @override
  String get notification_open_action => 'Open';

  @override
  String get app_sounds_mute => 'Mute app sounds';

  @override
  String get app_sounds_mute_hint =>
      'Stops the completion sound Ares plays while it is open. Notifications keep their own sound.';

  @override
  String get notifications_permission_denied =>
      'Notifications are blocked at the OS level. Enable them for this app in Android settings.';

  @override
  String get off_no_thinking => 'Off (no thinking)';

  @override
  String get offline_showing_the_last_known_activity =>
      'Offline — showing the last known activity.';

  @override
  String get offline_showing_the_last_known_chats =>
      'Offline — showing the last known chats';

  @override
  String get offline_showing_the_last_known_projects =>
      'Offline — showing the last known projects.';

  @override
  String get on_this_device => 'On this device';

  @override
  String get on_device => 'On-device';

  @override
  String get open_inbox => 'Open inbox';

  @override
  String open_inbox_2(Object count) {
    return 'Open inbox ($count)';
  }

  @override
  String get open_the_hermes_dashboard => 'Open the Hermes dashboard';

  @override
  String get optional_for_the_memory_cron_skills_settings_tabs_leave_blank =>
      'Optional. For the Memory/Cron/Skills/Settings tabs. Leave blank to use the default dashboard port (9119) with no login.';

  @override
  String get organization => 'Organization';

  @override
  String get other_answer => 'Other answer';

  @override
  String get overview => 'Overview';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get password_optional => 'Password (optional)';

  @override
  String get phone_or_tablet => 'Phone or tablet';

  @override
  String get pin_batch_and_undo => 'Pin, batch and undo';

  @override
  String get plugin_notifications => 'Plugin notifications';

  @override
  String get plugin_notifications_description =>
      'The gateway sent a notice while the app was in the background.';

  @override
  String get port => 'Port';

  @override
  String get preparing_attachments => 'Preparing attachments…';

  @override
  String get preview_truncated => 'Preview truncated';

  @override
  String get preview_unavailable => 'Preview unavailable';

  @override
  String get profile => 'Profile';

  @override
  String get profile_default_model => 'Profile default model';

  @override
  String profile_default_set_to_chats_with_their_own_model_keep(
    Object selectedModel,
  ) {
    return 'Profile default set to $selectedModel. Chats with their own model keep that override.';
  }

  @override
  String
  get profile_this_connection_chats_as_when_the_dashboard_serves_several =>
      'Profile this connection chats as when the dashboard serves several profiles. Leave blank for an isolated per-profile dashboard.';

  @override
  String get project => 'Project';

  @override
  String get project_actions => 'Project actions';

  @override
  String get project_chat => 'Project chat';

  @override
  String get project_chats_unavailable => 'Project chats unavailable';

  @override
  String get projects => 'Projects';

  @override
  String get projects_group_related_chats_files_and_activity_and_stay_in =>
      'Projects group related chats, files, and activity, and stay in sync with Hermes on your computer.';

  @override
  String
  get projects_need_a_desktop_gateway_connection_add_the_desktop_gateway =>
      'Projects need a Desktop Gateway connection. Add the Desktop Gateway URL to this connection to organize chats across your devices.';

  @override
  String get projects_unavailable => 'Projects unavailable';

  @override
  String get projects_activity_new_navigation =>
      'Projects, Activity — new navigation';

  @override
  String get promote_to_project => 'Promote to project';

  @override
  String get prompt => 'Prompt';

  @override
  String get protect_this_backup => 'Protect this backup';

  @override
  String get provider => 'Provider';

  @override
  String get proxy_injects_auth_app_sends_clean_requests =>
      'Proxy injects auth; app sends clean requests';

  @override
  String get quick_chat => 'Quick chat';

  @override
  String get quick_chats_appear_here_after_their_retention_period =>
      'Quick chats appear here after their retention period.';

  @override
  String get read_aloud => 'Read aloud';

  @override
  String get read_aloud_is_unavailable_on_this_device =>
      'Read aloud is unavailable on this device';

  @override
  String get reading_response_aloud => 'Reading response aloud';

  @override
  String get ready_to_upload => 'Ready to upload';

  @override
  String get reasoning => 'Reasoning';

  @override
  String get recently_completed => 'Recently completed';

  @override
  String get recently_active => 'Recently active';

  @override
  String get recovering_hermes => 'Recovering Hermes…';

  @override
  String get refresh => 'Refresh';

  @override
  String get regenerate_response => 'Regenerate response';

  @override
  String get remove_attachment => 'Remove attachment';

  @override
  String get rename => 'Rename';

  @override
  String get rename_chat => 'Rename chat';

  @override
  String get rename_project => 'Rename project';

  @override
  String get rename_space => 'Rename space';

  @override
  String rename_2(Object projectName) {
    return 'Rename $projectName';
  }

  @override
  String rename_3(Object name) {
    return 'Rename $name';
  }

  @override
  String get replace => 'Replace';

  @override
  String get repositories => 'Repositories';

  @override
  String
  get research_the_attached_content_verify_the_important_claims_and_cite =>
      'Research the attached content, verify the important claims, and cite sources.';

  @override
  String research_this_content_verify_the_important_claims_and_cite_sources(
    Object text,
  ) {
    return 'Research this content, verify the important claims, and cite sources:\n\n$text';
  }

  @override
  String reset_failed_the_secure_storage_may_need_reinstall(Object retryError) {
    return 'Reset failed: $retryError. The secure storage may need reinstall.';
  }

  @override
  String get reset_saved_connections => 'Reset saved connections';

  @override
  String get responding => 'Responding…';

  @override
  String response_closed_locally_gateway_stop_failed(Object error) {
    return 'Response closed locally; gateway stop failed: $error';
  }

  @override
  String get response_closed_locally_no_active_gateway_turn_was_found =>
      'Response closed locally; no active gateway turn was found.';

  @override
  String get response_complete => 'Response complete';

  @override
  String get response_complete_description =>
      'A turn completed while the app was in the background.';

  @override
  String get response_ready => 'Response ready';

  @override
  String get response_stopped => 'Response stopped.';

  @override
  String get restore => 'Restore';

  @override
  String get restore_configuration => 'Restore configuration';

  @override
  String get restore_project => 'Restore project';

  @override
  String get retry => 'Retry';

  @override
  String retry_failed_for_the_draft_and_prompt_were_kept(Object name) {
    return 'Retry failed for $name. The draft and prompt were kept.';
  }

  @override
  String get retry_upload => 'Retry upload';

  @override
  String retrying(Object name) {
    return 'Retrying $name…';
  }

  @override
  String get review_local_spaces => 'Review local spaces';

  @override
  String get review_or_promote_quick_chats_past_their_retention_period =>
      'Review or promote quick chats past their retention period';

  @override
  String get review_the_attached_content => 'Review the attached content.';

  @override
  String get run_only_this_command => 'Run only this command.';

  @override
  String get running_now => 'Running now';

  @override
  String get save => 'Save';

  @override
  String get save_changes => 'Save Changes';

  @override
  String get save_a_permanent_rule_in_the_hermes_configuration =>
      'Save a permanent rule in the Hermes configuration.';

  @override
  String get save_the_durable_facts_from_the_attached_content_to_memory =>
      'Save the durable facts from the attached content to memory, then confirm what was retained.';

  @override
  String save_the_durable_facts_from_this_content_to_memory_then(Object text) {
    return 'Save the durable facts from this content to memory, then confirm what was retained:\n\n$text';
  }

  @override
  String get save_your_connections_and_settings_to_an_encrypted_file_then =>
      'Save your connections and settings to an encrypted file, then restore them after reinstalling or on another device.';

  @override
  String save_2(Object filename) {
    return 'Save $filename';
  }

  @override
  String get schedule => 'Schedule';

  @override
  String get scheduled_jobs_and_their_last_runs =>
      'Scheduled jobs and their last runs';

  @override
  String get scheduled_tasks => 'Scheduled tasks';

  @override
  String get script_only_no_agent => 'Script only (no agent)';

  @override
  String get scroll_horizontally => 'Scroll horizontally';

  @override
  String get search_all_chats => 'Search all chats';

  @override
  String get search_all_message_content => 'Search all message content';

  @override
  String get search_chats => 'Search chats';

  @override
  String get search_conversations => 'Search conversations';

  @override
  String get search_loaded_chats => 'Search loaded chats';

  @override
  String get search_mode => 'Search mode';

  @override
  String get select_one_option_or_enter_another_answer =>
      'Select one option, or enter another answer.';

  @override
  String get select_one_or_more_options_then_continue =>
      'Select one or more options, then continue.';

  @override
  String get select_text => 'Select text';

  @override
  String get send => 'Send';

  @override
  String send_failed(Object error) {
    return 'Send failed: $error';
  }

  @override
  String send_failed_api_only_permission_denied(Object error) {
    return 'Send failed: $error. The server refused this write for the API key principal. If this chat is owned by the Dashboard, adding the Dashboard username and password for this connection may let it send; the server may also be refusing deliberately.';
  }

  @override
  String get send_message => 'Send message';

  @override
  String get send_test_notification => 'Send test notification';

  @override
  String get session_sources => 'Session Sources';

  @override
  String get session_deleted_from_remote_hermes =>
      'Session deleted from remote Hermes.';

  @override
  String session_search_failed(Object error) {
    return 'Session search failed: $error';
  }

  @override
  String get set_profile_default => 'Set profile default';

  @override
  String get settings => 'Settings';

  @override
  String get share_to_hermes => 'Share to Hermes';

  @override
  String get show_passphrase => 'Show passphrase';

  @override
  String get show_tool_calls_thinking_and_message_metadata =>
      'Show tools, reasoning, tasks and message details in collapsed sections. Off shows only the conversation.';

  @override
  String get signal_messages => 'Signal messages';

  @override
  String get skills => 'Skills';

  @override
  String skills_2(Object count) {
    return 'Skills ($count)';
  }

  @override
  String get skills_and_tools => 'Skills and tools';

  @override
  String get skip => 'Skip';

  @override
  String get slack_chats => 'Slack chats';

  @override
  String source(Object source) {
    return 'Source: $source';
  }

  @override
  String get space_actions => 'Space actions';

  @override
  String get spaces => 'Spaces';

  @override
  String get speak_to_hermes => 'Speak to Hermes';

  @override
  String get speech_recognition_is_unavailable =>
      'Speech recognition is unavailable';

  @override
  String get spoken_replies => 'Spoken replies';

  @override
  String get spoken_replies_off => 'Spoken replies off';

  @override
  String get spoken_replies_on => 'Spoken replies on';

  @override
  String get stalled_no_update_from_hermes => 'Stalled — no update from Hermes';

  @override
  String get start_something_new => 'Start something new';

  @override
  String get start_voice_input => 'Start voice input';

  @override
  String get starting_hermes => 'Starting Hermes…';

  @override
  String get media_card_download => 'Download file';

  @override
  String get media_card_tap_to_download => 'Tap to download';

  @override
  String get still_loading_your_projects => 'Still loading your projects.';

  @override
  String get stop => 'Stop';

  @override
  String get stop_response => 'Stop response';

  @override
  String get stop_voice_input => 'Stop voice input';

  @override
  String get submitted_waiting_for_hermes => 'Submitted, waiting for Hermes';

  @override
  String get suggest_projects_and_learn_from_your_corrections =>
      'Suggest Projects and learn from your corrections';

  @override
  String get summarize_the_attached_content =>
      'Summarize the attached content.';

  @override
  String summarize_this_content(Object text) {
    return 'Summarize this content:\n\n$text';
  }

  @override
  String get switch_profile => 'Switch profile';

  @override
  String get system => 'System';

  @override
  String get take_photo => 'Take photo';

  @override
  String get tap_to_add_a_remote_hermes_gateway_api_server_port =>
      'Tap + to add a remote Hermes Gateway\n(API Server, port 8642)';

  @override
  String get tap_the_button_to_start_a_new_chat =>
      'Tap the + button to start a new chat';

  @override
  String get telegram_messages => 'Telegram messages';

  @override
  String get terminal_sessions => 'Terminal sessions';

  @override
  String get test_notification_body =>
      'If you can see this, native notifications are working.';

  @override
  String get test_notification_sent => 'Test notification sent.';

  @override
  String get test_notification_title => 'Hermes notification test';

  @override
  String get test_notification_unsupported =>
      'Could not send the notification — check that the OS allows notifications.';

  @override
  String get text_size => 'Text size';

  @override
  String get text_size_preview => 'Text size preview';

  @override
  String text_size_2(Object label) {
    return 'Text size: $label';
  }

  @override
  String get the_api_key_could_not_be_stored_securely =>
      'The API key could not be stored securely.';

  @override
  String get the_project_will_move_to_archived_its_chats_and_files =>
      'The Project will move to Archived. Its chats and files stay intact, and you can restore it at any time.';

  @override
  String get the_project_will_move_to_archived_its_chats_and_files_2 =>
      'The Project will move to Archived. Its chats and files stay intact, and you can restore it later.';

  @override
  String get the_active_profile_did_not_return_any_selectable_models =>
      'The active profile did not return any selectable models.';

  @override
  String get the_backup_could_not_be_exported =>
      'The backup could not be exported.';

  @override
  String get the_backup_could_not_be_restored =>
      'The backup could not be restored.';

  @override
  String get the_connection_could_not_be_deleted_safely =>
      'The connection could not be deleted safely.';

  @override
  String get the_connection_could_not_be_stored_securely =>
      'The connection could not be stored securely.';

  @override
  String get the_dashboard_credentials_could_not_be_stored_securely =>
      'The dashboard credentials could not be stored securely.';

  @override
  String get the_detached_reply_failed => 'The detached reply failed.';

  @override
  String the_detached_reply_failed_2(Object error) {
    return 'The detached reply failed: $error';
  }

  @override
  String get the_file_contains_your_api_keys_and_dashboard_password_so =>
      'The file contains your API keys and dashboard password, so it is encrypted. Without this passphrase the backup cannot be restored.';

  @override
  String get the_last_turn_failed => 'The last turn failed';

  @override
  String the_local_connection_store_looks_damaged_you_can_reset_the(
    Object errorType,
  ) {
    return 'The local connection store looks damaged ($errorType). You can reset the saved connections and start fresh. Chats on your gateway are not affected.';
  }

  @override
  String get the_model_only_rewrites_your_question_into_a_short_full =>
      'The model only rewrites your question into a short full-text query. Hermes uses the provider credentials already configured on the host.';

  @override
  String get the_server_has_not_reported_folders_for_this_project_yet =>
      'The server has not reported folders for this project yet. Global Files stays available from More.';

  @override
  String get the_turn_failed => 'The turn failed';

  @override
  String get the_two_passphrases_do_not_match =>
      'The two passphrases do not match.';

  @override
  String get the_value_is_sent_directly_to_the_active_hermes_gateway =>
      'The value is sent directly to the active Hermes gateway and is not saved by this Android app.';

  @override
  String get there_are_no_visible_files_in_this_server_folder =>
      'There are no visible files in this server folder.';

  @override
  String get thinking_effort => 'Thinking effort';

  @override
  String get this_hermes_gateway_does_not_support_opening_a_project_yet =>
      'This Hermes gateway does not support opening a project yet. Update Hermes on the server to browse a project from your phone.';

  @override
  String this_hermes_gateway_does_not_support_opening_a_project_yet_desktop(
    String device,
  ) {
    return 'This Hermes gateway does not support opening a project yet. Update Hermes on the server to browse a project from this $device.';
  }

  @override
  String get this_hermes_gateway_is_older_than_server_side_projects_so =>
      'This Hermes gateway is older than server-side projects, so chats stay grouped on this device only. Update Hermes to share the same projects across your devices.';

  @override
  String get this_project_has_no_folder_to_open_the_chat_in =>
      'This Project needs a folder before you can start a chat in it. Add a folder and try again.';

  @override
  String get this_chat_has_no_messages_available_in_the_desktop_session =>
      'This chat has no messages available in the Desktop session yet.';

  @override
  String get this_creates_a_permanent_rule_in_hermes_review_the_full =>
      'This creates a permanent rule in Hermes. Review the full command before confirming.';

  @override
  String get this_gateway_does_not_host_projects_yet_update_the_gateway =>
      'This gateway does not host projects yet. Update the gateway to organize chats across your devices.';

  @override
  String get this_permanently_deletes_the_project_chats_will_not_be_deleted =>
      'This permanently deletes the Project. Chats will not be deleted; they’ll return to Unassigned.';

  @override
  String get this_server_doesn_t_offer_background_recovery_chats_run_live =>
      'This server doesn\'t offer background recovery — chats run live';

  @override
  String get this_week => 'This week';

  @override
  String get titles_previews_and_models => 'Titles, previews, and models';

  @override
  String get tool_activity => 'Tool activity';

  @override
  String get trigger_now => 'Trigger now';

  @override
  String get received_outcome_unknown => 'Turn ended — outcome unconfirmed';

  @override
  String get turn_completed => 'Turn completed';

  @override
  String get turn_failed => 'Turn failed';

  @override
  String get turn_failed_description =>
      'A background turn ended with an error.';

  @override
  String get turn_recovery_failed => 'Turn recovery failed';

  @override
  String get unable_to_prepare_this_file_try_another_one =>
      'Unable to prepare this file. Try another one.';

  @override
  String get unable_to_prepare_this_image_try_another_one =>
      'Unable to prepare this image. Try another one.';

  @override
  String unable_to_prepare(Object name) {
    return 'Unable to prepare $name.';
  }

  @override
  String get unable_to_read_the_selected_image_the_selection_was_kept =>
      'Unable to read the selected image. The selection was kept.';

  @override
  String get unassigned => 'Unassigned';

  @override
  String get unassigned_chats => 'Unassigned chats';

  @override
  String get untitled_chat => 'Untitled chat';

  @override
  String get untitled_session => 'Untitled session';

  @override
  String get update_api_key => 'Update API Key';

  @override
  String get upload_failed => 'Upload failed';

  @override
  String get upload_failed_tap_retry => 'Upload failed • tap retry';

  @override
  String uploading(Object index, Object name, Object total) {
    return 'Uploading $index/$total: $name';
  }

  @override
  String get use_as_is => 'Use as is';

  @override
  String get use_at_least_8_characters => 'Use at least 8 characters.';

  @override
  String get use_for_cron_jobs_backed_by_scripts =>
      'Use for cron jobs backed by scripts.';

  @override
  String get use_on_device => 'Use on-device';

  @override
  String get use_the_attached_content_to_identify_and_fill_the_relevant =>
      'Use the attached content to identify and fill the relevant document or form fields. Ask before submitting anything.';

  @override
  String use_this_content_to_identify_and_fill_the_relevant_document(
    Object text,
  ) {
    return 'Use this content to identify and fill the relevant document or form fields. Ask before submitting anything:\n\n$text';
  }

  @override
  String get used_for_hosted_path_prefixes_and_for_the_settings_memory =>
      'Used for hosted path prefixes and for the Settings, Memory, Skills and Cron tabs. Leave username/password blank for an open dashboard, or enable proxied mode when your reverse proxy injects dashboard auth.';

  @override
  String get username_optional => 'Username (optional)';

  @override
  String using(Object displayName) {
    return 'Using $displayName…';
  }

  @override
  String get verbose_mode => 'Verbose Mode';

  @override
  String get message_metadata => 'Message details';

  @override
  String get voice => 'Voice';

  @override
  String voice_setup_failed(Object error) {
    return 'Voice setup failed: $error';
  }

  @override
  String get waiting_for_your_input => 'Waiting for your input';

  @override
  String get what_hermes_knows_how_to_do => 'What Hermes knows how to do';

  @override
  String get what_should_the_agent_do => 'What should the agent do?';

  @override
  String get whatsapp_messages => 'WhatsApp messages';

  @override
  String get which_project => 'Which project?';

  @override
  String get workspace => 'Workspace';

  @override
  String get wrap_lines => 'Wrap lines';

  @override
  String you_can_attach_up_to_items(Object maxRemoteAttachmentDrafts) {
    return 'You can attach up to $maxRemoteAttachmentDrafts items.';
  }

  @override
  String get your_answer => 'Your answer';

  @override
  String get e_g_dashboard => 'e.g. /dashboard';

  @override
  String get e_g_dashboard_proxy_path_before_api =>
      'e.g. /dashboard (proxy path before /api/)';

  @override
  String get e_g_profile_peter => 'e.g. /profile/peter';

  @override
  String get e_g_sol => 'e.g. sol';

  @override
  String get e_g_0_9_or_every_2h => 'e.g., 0 9 * * * or every 2h';

  @override
  String get e_g_daily_backup => 'e.g., Daily backup';

  @override
  String downloaded(Object filename) {
    return '$filename downloaded';
  }

  @override
  String activity_name_status(Object displayName, Object statusLabel) {
    return '$displayName: $statusLabel';
  }

  @override
  String connection_status_label(Object connectionLabel, Object label) {
    return '$connectionLabel $label';
  }

  @override
  String get example_host_hint =>
      '192.168.1.50, 100.x.y.z, or hermes-machine.tailnet.ts.net';

  @override
  String get example_profile_prefix_hint_full =>
      'e.g. /profile/peter (proxy path before /api/ and /v1/)';

  @override
  String and_more(Object count) {
    return 'and $count more';
  }

  @override
  String chats_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats',
      one: '$count chat',
    );
    return '$_temp0';
  }

  @override
  String on_this_device_only(Object chats) {
    return '$chats · on this device only';
  }

  @override
  String spaces_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count spaces',
      one: '$count space',
    );
    return '$_temp0';
  }

  @override
  String get no_new_projects_needed => 'no new projects needed';

  @override
  String projects_to_create(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count projects to create',
      one: '$count project to create',
    );
    return '$_temp0';
  }

  @override
  String chats_migrated_projects_created(
    Object createdProjects,
    Object linkedSessions,
  ) {
    return '$linkedSessions chats migrated · $createdProjects projects created';
  }

  @override
  String chats_stayed_in_local_spaces(Object unlinkedSessions) {
    return '$unlinkedSessions chats stayed in local Spaces and can be retried safely.';
  }

  @override
  String model_recommended(Object provider) {
    return '$provider • Recommended: small and inexpensive';
  }

  @override
  String session_meta(Object count, Object model, Object time) {
    return '$count msgs • $model • $time';
  }

  @override
  String model_scope_label(Object model, Object scope) {
    return '$model • $scope';
  }

  @override
  String get this_chat => 'this chat';

  @override
  String get profile_default => 'profile default';

  @override
  String minutes_ago(Object count) {
    return '${count}m ago';
  }

  @override
  String hours_ago(Object count) {
    return '${count}h ago';
  }

  @override
  String days_ago(Object count) {
    return '${count}d ago';
  }

  @override
  String get now_label => 'now';

  @override
  String get latest_label => 'Latest';

  @override
  String new_count_indicator(Object count) {
    return '$count new';
  }

  @override
  String new_messages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new messages',
      one: '$count new message',
    );
    return '$_temp0';
  }

  @override
  String activity_failed_summary(Object failures, Object total) {
    return '$failures failed • $total total';
  }

  @override
  String activity_completed_summary(Object count) {
    return '$count completed';
  }

  @override
  String tool_start_observed(Object time) {
    return 'Start observed $time (local)';
  }

  @override
  String tool_last_observed(Object time) {
    return 'Last observed $time (local)';
  }

  @override
  String tool_result_recorded(Object time) {
    return 'Result recorded $time (local)';
  }

  @override
  String get tool_time_unavailable => 'Time unavailable';

  @override
  String get hermes_is_using_a_tool => 'Hermes is using a tool';

  @override
  String hermes_is_using_tools(Object count) {
    return 'Hermes is using $count tools';
  }

  @override
  String delegated_tasks_completed(Object count) {
    return '$count delegated task(s) completed';
  }

  @override
  String delegated_tasks_active(Object count) {
    return '$count delegated task(s) active';
  }

  @override
  String branch_main(Object label) {
    return '$label · main';
  }

  @override
  String get you_heading => '## You';

  @override
  String get hermes_heading => '## Hermes';

  @override
  String get action_label => 'Action';

  @override
  String get destination_label => 'Destination';

  @override
  String get markdown_source => 'Source';

  @override
  String get preview_label => 'Preview';

  @override
  String get share_action_summarize => 'Summarize';

  @override
  String get share_action_explain => 'Explain';

  @override
  String get share_action_research => 'Research';

  @override
  String get share_action_remember => 'Remember';

  @override
  String get text_size_small => 'Small';

  @override
  String get text_size_default => 'Default';

  @override
  String get text_size_large => 'Large';

  @override
  String get text_size_extra_large => 'Extra large';

  @override
  String get text_size_use_system_description =>
      'Use Android accessibility text size exactly.';

  @override
  String text_size_percent_description(Object percent) {
    return '$percent% of the Android text size.';
  }

  @override
  String text_size_label_description(Object description, Object label) {
    return '$label — $description';
  }

  @override
  String files_skipped(Object count) {
    return '$count file(s) skipped: limit, size, unreadable, or sensitive filename.';
  }

  @override
  String model_scope_applied(Object effort, Object model) {
    return '$model • $effort now apply only to this chat.';
  }

  @override
  String get reasoning_minimal => 'Minimal';

  @override
  String get reasoning_low => 'Low';

  @override
  String get reasoning_medium => 'Medium';

  @override
  String get reasoning_high => 'High';

  @override
  String get reasoning_max => 'Max';

  @override
  String get reasoning_ultra => 'Ultra';

  @override
  String get status_running => 'Running';

  @override
  String get status_failed => 'Failed';

  @override
  String get status_done => 'Done';

  @override
  String get status_idle => 'Idle';

  @override
  String get upload_status_uploading => 'Uploading';

  @override
  String get upload_status_uploaded => 'Uploaded';

  @override
  String attachment_count(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attachments',
      one: '$count attachment',
    );
    return '$_temp0';
  }

  @override
  String get action_create => 'create';

  @override
  String get action_rename => 'rename';

  @override
  String get action_archive => 'archive';

  @override
  String get action_restore => 'restore';

  @override
  String get action_delete => 'delete';

  @override
  String get migrate => 'Migrate';

  @override
  String assigned_chats(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count assigned chats',
      one: '$count assigned chat',
    );
    return '$_temp0';
  }

  @override
  String get date_today => 'Today';

  @override
  String get date_yesterday => 'Yesterday';

  @override
  String get date_earlier => 'Earlier';

  @override
  String get nav_home => 'Home';

  @override
  String get nav_more => 'More';

  @override
  String get status_completed => 'Completed';

  @override
  String get filter_all => 'All';

  @override
  String get filter_recent => 'Recent';

  @override
  String connection_address_key(Object address, Object status) {
    return '$address  •  Key: $status';
  }

  @override
  String model_via_provider(Object model, Object provider) {
    return '$model  \nvia `$provider`';
  }

  @override
  String get deny => 'Deny';

  @override
  String get connect => 'Connect';

  @override
  String get appearance => 'Appearance';

  @override
  String get connection_section => 'Connection';

  @override
  String get about => 'About';

  @override
  String version_label(Object version) {
    return 'Version $version';
  }

  @override
  String get matched => 'Matched';

  @override
  String get search => 'Search';

  @override
  String get on => 'On';

  @override
  String get off => 'Off';

  @override
  String get reasoning_off => 'Off';

  @override
  String get hermes_response_ready => 'Hermes response ready';

  @override
  String get admin_password_needed => 'Administrator password needed';

  @override
  String get hermes_needs_a_sudo_password_for_the_pending_terminal_command =>
      'Hermes needs a sudo password for the pending terminal command.';

  @override
  String get sudo_password => 'Sudo password';

  @override
  String get secret_needed => 'Secret needed';

  @override
  String get hermes_needs_a_secret_for_the_pending_skill =>
      'Hermes needs a secret for the pending skill.';

  @override
  String get secret_value => 'Secret value';

  @override
  String get attached_file => 'Attached file';

  @override
  String get pin_chat => 'Pin chat';

  @override
  String get unpin_chat => 'Unpin chat';

  @override
  String get pinned_chats => 'Pinned';

  @override
  String could_not_update_chat_pin(Object error) {
    return 'Could not update chat pin: $error';
  }

  @override
  String get could_not_save_chat_spaces =>
      'Could not save chat spaces on this device';

  @override
  String get chat_density => 'Chat density';

  @override
  String chat_density_2(Object label) {
    return 'Chat density: $label';
  }

  @override
  String get chat_density_comfortable => 'Comfortable';

  @override
  String get chat_density_compact => 'Compact';

  @override
  String get chat_density_comfortable_description =>
      'Roomier bubbles with a sender label above each message.';

  @override
  String get chat_density_compact_description =>
      'Tighter, unlabelled bubbles so more messages fit on screen.';

  @override
  String chat_density_label_description(Object description, Object label) {
    return '$label — $description';
  }

  @override
  String
  get compact_removes_the_you_and_hermes_labels_and_trims_bubble_padding_spacing_and_side_margins =>
      'Compact removes the You and Hermes labels and trims bubble padding, spacing, and side margins.';

  @override
  String get client_certificate_mtls => 'Client certificate (mTLS)';

  @override
  String get tailnet_title => 'Embedded Tailscale';

  @override
  String get tailnet_subtitle =>
      'Route only this saved Hermes host and port through an in-process node. No Android VPN is used.';

  @override
  String get tailnet_enable => 'Use embedded Tailscale for this connection';

  @override
  String get tailnet_unavailable =>
      'Native Tailscale support is not present in this build. The connection remains unchanged.';

  @override
  String get tailnet_auth_key => 'Tailscale auth key';

  @override
  String get tailnet_auth_key_hint =>
      'Required for first registration; cleared after success';

  @override
  String get tailnet_auth_key_masked => 'Auth key stored securely: ';

  @override
  String get tailnet_control_url => 'Control URL (optional, for Headscale)';

  @override
  String get tailnet_control_url_hint => 'https://headscale.example';

  @override
  String get tailnet_hostname => 'Tailnet hostname';

  @override
  String get tailnet_ephemeral => 'Ephemeral node';

  @override
  String get tailnet_ephemeral_hint =>
      'Remove this node automatically after it goes offline.';

  @override
  String get tailnet_status => 'Node status';

  @override
  String get tailnet_retry => 'Retry start';

  @override
  String get tailnet_forget => 'Forget node';

  @override
  String get tailnet_forget_title => 'Forget this Tailscale node?';

  @override
  String get tailnet_forget_body =>
      'Ares will log the node out, close its proxy, disable this connection’s opt-in, and erase the saved auth key. Reusable node state cannot be restored after a successful logout.';

  @override
  String get tailnet_forget_confirm => 'Forget node';

  @override
  String get tailnet_cancel => 'Cancel';

  @override
  String get tailnet_acl_guidance =>
      'Use a tagged, reusable auth key restricted to this device. The tailnet ACL must allow this node to reach only the Hermes host and port. External URLs, browser sign-in, WebRTC, and radio are not routed.';

  @override
  String get tailnet_validation =>
      'Check the hostname, control URL, and tskey- auth key. The control URL cannot contain credentials, a query, or a fragment.';

  @override
  String get tailnet_save_first =>
      'Save this connection before configuring embedded Tailscale.';

  @override
  String get tailnet_operation_failed =>
      'The Tailscale settings could not be changed. No direct-network fallback was enabled.';

  @override
  String get tailnet_registration_failed =>
      'Tailscale did not accept this phone. The auth key may already have been used, or it has expired or been revoked. Create a new key in the Tailscale admin console and try again.';

  @override
  String get client_certificate_mtls_description =>
      'Present a certificate when an HTTPS proxy requires mutual TLS.';

  @override
  String get client_certificate_https_only =>
      'Client certificates are only used for HTTPS connections.';

  @override
  String get choose_certificate => 'Choose certificate';

  @override
  String get certificate_password => 'Certificate password';

  @override
  String get this_certificate_is_password_protected =>
      'This certificate is password-protected. It opens as you type.';

  @override
  String get enter_the_certificate_password_to_finish_loading_it =>
      'Enter the certificate password to finish loading the certificate you chose.';

  @override
  String get client_certificate_required =>
      'Load a client certificate or turn off the client certificate option.';

  @override
  String client_certificate_loaded(String label) {
    return 'Loaded: $label';
  }

  @override
  String get remove_certificate => 'Remove certificate';

  @override
  String get certificate_import_failed =>
      'That certificate could not be loaded.';

  @override
  String get background_work => 'Background work';

  @override
  String get keep_chats_active_in_background =>
      'Keep chats active in the background';

  @override
  String get background_work_description =>
      'Keep user-started chats connected while this app is in the background. Idle connections may disconnect. Uses more battery and network data. Turning this off does not stop work on the server.';

  @override
  String get background_work_limits =>
      'Android may still suspend connections during Doze or end the app process. Notifications after process death require the separate push setup. Force stop is not supported.';

  @override
  String get background_work_disclosure =>
      'A required service notification stays visible while background protection is active, even when optional chat notifications are off.';

  @override
  String get battery_optimisation_settings => 'Battery optimisation settings';

  @override
  String get battery_optimisation_description =>
      'Open Android settings to review battery restrictions. No exemption is requested automatically, and changing settings does not guarantee delivery.';

  @override
  String get battery_settings_unavailable =>
      'Battery settings could not be opened on this device.';

  @override
  String get background_work_save_failed =>
      'Could not save the background work setting.';

  @override
  String get ongoing_chat_channel_name => 'Active chats';

  @override
  String get ongoing_chat_channel_description =>
      'Quiet status updates for unresolved user-started chats';

  @override
  String get task_timeline => 'Task timeline';

  @override
  String get task_refresh_history => 'Refresh task history';

  @override
  String get task_live_preview => 'Live preview from parent events';

  @override
  String get task_preview_explanation =>
      'Latest exposed preview only; not a recorded transcript row.';

  @override
  String get task_preview => 'Preview';

  @override
  String get task_recorded_history => 'Recorded task history';

  @override
  String get task_loading_history => 'Loading task history…';

  @override
  String get task_empty_history =>
      'No recorded messages yet. The task may not have flushed its history; this does not mean it produced no work.';

  @override
  String get task_load_older => 'Load older';

  @override
  String get task_default_goal => 'Delegated task';

  @override
  String task_status(Object status) {
    return 'Status: $status';
  }

  @override
  String task_identity(Object id) {
    return 'Task: $id';
  }

  @override
  String task_stored_session(Object id) {
    return 'Stored session: $id';
  }

  @override
  String task_delegation(Object id) {
    return 'Delegation: $id';
  }

  @override
  String get task_read_only_notice =>
      'Read-only · recorded history may appear after the task flushes. Refresh to check again.';

  @override
  String task_row_label(Object id, Object role) {
    return '$role · row $id';
  }

  @override
  String get task_role_assistant => 'Assistant';

  @override
  String get task_role_user => 'User';

  @override
  String get task_role_tool => 'Tool';

  @override
  String task_tool_call(Object name) {
    return 'Tool call · $name';
  }

  @override
  String task_tool_result(Object name) {
    return 'Tool result · $name';
  }

  @override
  String task_call_details(Object arguments, Object id) {
    return 'Call ID: $id\nArguments\n$arguments';
  }

  @override
  String task_result_details(Object id, Object result) {
    return 'Call ID: $id\nResult\n$result';
  }

  @override
  String get task_not_supplied => 'Not supplied';

  @override
  String get task_missing_arguments => 'Arguments not retained by the server.';

  @override
  String get task_image_placeholder => '[image]';

  @override
  String get task_invalid_reference =>
      'Task transcript unavailable: invalid stored session reference.';

  @override
  String get task_auth_required =>
      'Task transcript unavailable: configure Dashboard authentication for this gateway. The API-server key cannot read task reasoning.';

  @override
  String get task_auth_rejected =>
      'Task transcript unavailable: Dashboard authentication was rejected. Check this gateway’s Dashboard settings.';

  @override
  String get task_incompatible_history =>
      'Task transcript unavailable: this Dashboard does not provide compatible bounded raw history for the selected profile.';

  @override
  String get task_identity_unproven =>
      'Task transcript unavailable: the Dashboard could not prove the exact stored session or its compression lineage. No transcript from another session is shown.';

  @override
  String get task_partial_compression =>
      'Partial history: this task continued after compression, but this gateway has not exposed a verifiable newer reference. The final reply may be missing. Automatic refresh is paused; use Refresh to retry.';

  @override
  String get task_partial_ancestors =>
      'Partial history: this gateway omits compression ancestors for this task. Earlier task segments may be missing. Known rows are retained; use Refresh to retry.';

  @override
  String get task_missing_reference =>
      'Task transcript unavailable: this server did not retain its session reference.';

  @override
  String get task_missing_row_identity =>
      'Task transcript unavailable: this server did not supply durable message row identities.';

  @override
  String get task_history_not_ready =>
      'Task history is not available yet (HTTP 404). The task may not have flushed, or this Dashboard may not support task history. Retry to check again.';

  @override
  String get task_refresh_failed =>
      'Could not refresh task history. Check the connection and retry.';

  @override
  String get task_status_interrupted => 'Interrupted';

  @override
  String get task_status_cancelled => 'Cancelled';

  @override
  String get task_status_requested => 'Requested';

  @override
  String get task_status_thinking => 'Thinking';

  @override
  String get task_status_tool => 'Using a tool';

  @override
  String get task_status_pending => 'Pending';

  @override
  String get task_status_dispatched => 'Dispatched';

  @override
  String task_status_unknown(Object status) {
    return 'Unknown status: $status';
  }

  @override
  String task_tasks_finished(Object count) {
    return '$count delegated task(s) finished';
  }

  @override
  String get activity_status_unconfirmed => 'Status unconfirmed';

  @override
  String get activity_recently_updated => 'Recently updated';

  @override
  String get activity_reconnecting => 'Reconnecting — checking the turn status';

  @override
  String get activity_outcome_unknown =>
      'The turn’s outcome could not be confirmed. Open the chat to check.';

  @override
  String get activity_chat_updated_detail =>
      'Chat activity recorded by the gateway; live turn status is unavailable.';

  @override
  String get activity_updated => 'Updated';

  @override
  String get activity_empty_title => 'No recent activity';

  @override
  String get activity_empty_detail =>
      'Turns started in this app and gateway chats updated in the last 7 days appear here.';

  @override
  String get activity_read_error =>
      'Activity could not read its turn records or gateway chats. Check the connection and try again.';

  @override
  String get activity_chat_unavailable =>
      'This chat is no longer available, or the gateway could not be reached.';

  @override
  String get activity_partial_title => 'Activity partially loaded';

  @override
  String get activity_partial_detail =>
      'Showing a limited window of gateway activity. More chats may exist; pull to refresh.';

  @override
  String get provider_usage => 'Recorded usage';

  @override
  String get provider_usage_notice =>
      'Hermes usage for the last 30 days, not account credits or model pricing. Configure provider credentials on the Hermes server; this app does not store provider API keys.';

  @override
  String get provider_usage_failed => 'Could not load recorded usage.';

  @override
  String get provider_usage_empty => 'No recorded usage for this provider.';

  @override
  String provider_usage_counts(String sessions, String input, String output) {
    return '$sessions sessions · Input: $input · Output: $output';
  }

  @override
  String provider_usage_costs(String estimated, String actual) {
    return 'Estimated: $estimated · Reported: $actual';
  }

  @override
  String get provider_quota_codex => 'OpenAI Codex subscription';

  @override
  String get provider_quota_claude => 'Claude subscription';

  @override
  String get provider_quota_openai_api => 'OpenAI API recorded usage';

  @override
  String get provider_quota_notice =>
      'Provider-reported subscription windows, separate from Hermes recorded usage and API billing. Accounts are shown separately; model limits do not mean the whole account is exhausted.';

  @override
  String get provider_quota_windows_notice =>
      'Codex and Claude subscriptions use five-hour session and weekly limits. Only provider-reported windows are shown; missing limits and reset times remain unavailable. Weekly limits may apply to the account or specific models.';

  @override
  String get provider_quota_five_hour_session => '5-hour session';

  @override
  String get provider_quota_unavailable =>
      'Subscription allowance unavailable.';

  @override
  String get provider_quota_failed =>
      'Could not refresh subscription allowance. Any retained values are from the previous read.';

  @override
  String get provider_quota_account => 'Account';

  @override
  String get provider_quota_unknown => 'unknown';

  @override
  String provider_quota_state(String state) {
    return 'Account state: $state';
  }

  @override
  String provider_quota_scope(String scope) {
    return 'Scope: $scope';
  }

  @override
  String provider_quota_percent(String used, String remaining) {
    return '$used% used · $remaining% remaining';
  }

  @override
  String provider_quota_reset(String reset) {
    return 'Resets: $reset';
  }

  @override
  String get provider_quota_reset_unknown => 'Reset time unavailable.';

  @override
  String get auxiliary_models => 'Auxiliary models';

  @override
  String get auxiliary_notice =>
      'Choose models for individual tasks. Custom endpoints must be managed on the server. Auto follows the task’s inheritance rules.';

  @override
  String get auxiliary_inherit => 'Auto (inherit)';

  @override
  String get auxiliary_unavailable => 'Auxiliary settings are unavailable.';

  @override
  String get provider_oauth_title => 'Provider sign-in';

  @override
  String get provider_oauth_more_subtitle =>
      'Manage provider login on your Hermes host';

  @override
  String get provider_oauth_settings_subtitle =>
      'Sign in on your Hermes host; provider tokens stay off this device';

  @override
  String get provider_oauth_intro =>
      'Sign in with your provider in an external browser. Tokens are stored only on your Hermes host, not this device. Signing in does not select a chat model in this app.';

  @override
  String provider_oauth_browser_instruction(String provider) {
    return 'Authorize $provider in the browser. If Ares does not reopen automatically, copy the full redirect URL or authorization code and paste it below.';
  }

  @override
  String get provider_oauth_anthropic_instruction =>
      'After authorizing, copy the complete code shown by Anthropic, including # and all text after it, and paste it below.';

  @override
  String get provider_oauth_paste_label => 'Redirect URL or authorization code';

  @override
  String get provider_oauth_submit_code => 'Complete sign-in';

  @override
  String get provider_oauth_connected => 'Connected. Model list refreshed.';

  @override
  String get provider_oauth_model_refresh_failed =>
      'Connected, but the model list could not be refreshed. Retry.';

  @override
  String get provider_oauth_code_required =>
      'Paste the redirect URL or authorization code first.';

  @override
  String get provider_oauth_done => 'Done';

  @override
  String provider_oauth_computer_required(String command) {
    return 'This provider requires its CLI on a computer: $command';
  }

  @override
  String get provider_oauth_qwen_discontinued =>
      'Qwen legacy CLI OAuth login is discontinued. On this phone, add a Qwen API key under Cloud providers → API keys, then choose a Qwen model.';

  @override
  String provider_oauth_qwen_discontinued_desktop(String device) {
    return 'Qwen legacy CLI OAuth login is discontinued. On this $device, add a Qwen API key under Cloud providers → API keys, then choose a Qwen model.';
  }

  @override
  String get provider_oauth_claude_code_required =>
      'This card requires the Claude Code CLI on a computer. Run claude setup-token there to create its credentials. For phone browser sign-in, use Anthropic Account instead.';

  @override
  String get provider_oauth_defaults_notice =>
      'Some host flows, including Nous free-tier account replacement, may update host defaults. Review your host settings after signing in.';

  @override
  String get provider_oauth_transport_init_failed =>
      'The selected secure dashboard transport could not be initialized. Check its TLS identity and connection settings.';

  @override
  String get provider_oauth_https_required =>
      'Provider sign-in requires an HTTPS Hermes dashboard connection.';

  @override
  String get provider_oauth_auth_required =>
      'Configure dashboard password authentication or a trusted proxy before signing in.';

  @override
  String get provider_oauth_catalog_failed =>
      'Provider sign-in is unavailable on this host. Check dashboard authentication and update the host if it does not support provider OAuth.';

  @override
  String get provider_oauth_expired => 'Sign-in expired. Start again.';

  @override
  String get provider_oauth_start_failed =>
      'Could not start secure provider sign-in. Please try again.';

  @override
  String get provider_oauth_denied => 'Sign-in was denied. Start again.';

  @override
  String get provider_oauth_cancelled => 'Sign-in cancelled.';

  @override
  String get provider_oauth_host_failed =>
      'The host could not complete sign-in. Start again.';

  @override
  String get provider_oauth_poll_failed =>
      'Could not check sign-in status. Start again.';

  @override
  String provider_oauth_cancellation_unconfirmed(String message) {
    return '$message Cancellation could not be confirmed; the host session may continue until it expires.';
  }

  @override
  String get provider_oauth_browser_failed =>
      'Could not open the external browser. Try again or cancel sign-in.';

  @override
  String get provider_oauth_retry => 'Retry';

  @override
  String provider_oauth_complete(String provider) {
    return 'Complete sign-in for $provider';
  }

  @override
  String get provider_oauth_code_instruction =>
      'Enter this temporary code on the provider page:';

  @override
  String get provider_oauth_waiting =>
      'Waiting for approval. This session expires automatically.';

  @override
  String get provider_oauth_open_browser => 'Open provider in browser';

  @override
  String get provider_oauth_cancel => 'Cancel sign-in';

  @override
  String get provider_oauth_signed_out => 'Not signed in on host';

  @override
  String get provider_oauth_sign_in_again => 'Sign in again';

  @override
  String get provider_oauth_sign_in => 'Sign in';

  @override
  String get provider_oauth_cli_required =>
      'Sign in using the provider CLI on your Hermes host. This host does not offer an in-app login for this provider.';

  @override
  String get provider_oauth_checking_account =>
      'Approval received. Checking host account…';

  @override
  String get provider_oauth_verification_unavailable =>
      'Approval received; account verification unavailable. Open Usage to refresh account usage.';

  @override
  String provider_oauth_verified_account(String email) {
    return 'Signed in on the Hermes host as $email. Open Usage to refresh account usage.';
  }

  @override
  String get provider_oauth_credentials_unverified =>
      'Host reports credentials available; account identity unverified.';

  @override
  String get provider_oauth_account_status_unknown =>
      'Host account status unavailable.';

  @override
  String get app_language => 'App language';

  @override
  String get app_language_system => 'Same as phone';

  @override
  String get auto_archives_after_72_hours => 'Auto-archives after 72 hours';

  @override
  String get automation => 'Automation';

  @override
  String get voice_recording_start => 'Record voice message';

  @override
  String get voice_recording_pause => 'Pause recording';

  @override
  String get voice_recording_preview => 'Play recording';

  @override
  String get voice_recording_resume => 'Continue recording';

  @override
  String get voice_recording_send => 'Send voice message';

  @override
  String get voice_recording_discard => 'Discard recording';

  @override
  String get voice_recording_processing => 'Preparing voice message…';

  @override
  String voice_recording_elapsed(String time) {
    return 'Recording $time';
  }

  @override
  String voice_recording_draft(String time) {
    return 'Voice message $time';
  }

  @override
  String get voice_recording_permission =>
      'Allow microphone access to record a voice message.';

  @override
  String get voice_recording_limit =>
      'This recording has reached the ten-minute limit.';

  @override
  String get voice_recording_empty => 'No audio was recorded. Try again.';

  @override
  String get voice_recording_failed =>
      'Could not process the recording. Any saved fragments have been kept.';

  @override
  String get voice_recording_unconfirmed =>
      'Delivery was not confirmed. Your recording is saved. Check the chat before trying again.';

  @override
  String get voice_recording_submit_failed =>
      'Could not send the voice message. Your recording is saved. Check the connection, Dashboard access and server transcription settings.';

  @override
  String get voice_recording_pause_playback => 'Pause playback';

  @override
  String get projects_root_title => 'Projects folder on the server';

  @override
  String get projects_root_more_subtitle =>
      'Where new server-side Project folders are created';

  @override
  String get projects_root_description =>
      'Projects you create on this phone get their folder here. Point it at the folder Hermes itself uses so the phone and the server share the same Projects.';

  @override
  String projects_root_description_desktop(String device) {
    return 'Projects you create on this $device get their folder here. Point it at the folder Hermes itself uses so this $device and the server share the same Projects.';
  }

  @override
  String get projects_root_label => 'Projects root path';

  @override
  String projects_root_default_hint(String path) {
    return 'Server default: $path';
  }

  @override
  String get projects_root_locked_title => 'Set by the server';

  @override
  String get projects_root_locked_explanation =>
      'This server restricts file access to a single root, so the Projects folder cannot be changed from the app.';

  @override
  String get projects_root_saved => 'Projects folder saved.';

  @override
  String get projects_root_reset => 'Use the server default';

  @override
  String get projects_root_invalid_empty => 'Enter a folder path.';

  @override
  String get projects_root_invalid_absolute =>
      'Enter an absolute path that starts with a slash.';

  @override
  String get projects_root_invalid_segments =>
      'Remove dot segments and control characters from the path.';

  @override
  String get projects_root_unsupported =>
      'Not supported on this connection. A Desktop Gateway connection with Dashboard access is needed to read or change the server\'s Projects folder.';

  @override
  String get projects_root_unavailable =>
      'Could not read the server\'s Projects folder. Check the Dashboard connection, then retry.';

  @override
  String get adopt_folder_action => 'Add an existing folder';

  @override
  String adopt_folder_description(String root) {
    return 'Folders under $root that are not registered as a Project yet.';
  }

  @override
  String adopt_folder_registered(String name) {
    return 'Already a Project: $name';
  }

  @override
  String get adopt_folder_none =>
      'Every folder under this path is already a Project.';

  @override
  String get adopt_folder_unsupported =>
      'This connection cannot list server folders. Enter the absolute path of an existing folder instead.';

  @override
  String adopt_folder_failed(String error) {
    return 'Could not list server folders: $error';
  }

  @override
  String get adopt_folder_manual_label => 'Existing folder path';

  @override
  String get adopt_folder_name_label => 'Project name';

  @override
  String get adopt_folder_add => 'Add as Project';

  @override
  String adopt_folder_added(String name, String path) {
    return '$name now uses $path';
  }

  @override
  String adopt_folder_error(String error) {
    return 'Could not add the folder: $error';
  }

  @override
  String adopt_folder_folderless(String name) {
    return '$name was created, but the folder was not attached. Attach it from Hermes on the server.';
  }

  @override
  String get slash_commands => 'Slash commands';

  @override
  String get slash_commands_loading => 'Loading commands…';

  @override
  String get slash_commands_empty => 'No matching commands';

  @override
  String slash_command_info_alias(String alias, String command) {
    return '$alias is an alias of $command';
  }

  @override
  String get slash_command_info_no_description => 'No description available.';

  @override
  String get slash_command_info_arguments_options =>
      'Takes one option from a fixed list.';

  @override
  String get slash_command_info_arguments_text =>
      'Takes text after the command.';

  @override
  String get slash_command_info_arguments_mixed =>
      'Takes an option or text after the command.';

  @override
  String get slash_command_output => 'Command output';

  @override
  String get slash_command_no_output => 'The command completed with no output.';

  @override
  String get slash_command_delivery_unknown =>
      'The command was sent but its reply never arrived. It may still be running on the gateway, so your draft was kept. Check the gateway before retrying.';

  @override
  String get slash_command_failed => 'The command could not be run.';

  @override
  String get slash_command_unsupported =>
      'This command is not available on this server.';

  @override
  String get slash_sessions_inline =>
      'Open the session list to choose a chat. Your draft was kept.';

  @override
  String get composer_snippets => 'Prompt snippets';

  @override
  String get composer_snippets_description =>
      'Pick a starter prompt to drop into the composer.';

  @override
  String get composer_snippet_review => 'Code review';

  @override
  String get composer_snippet_review_body =>
      'Audit the current change for regressions, dropped edge cases and missing tests.';

  @override
  String get composer_snippet_review_text =>
      'Please review this for bugs, regressions and missing tests.';

  @override
  String get composer_snippet_plan => 'Implementation plan';

  @override
  String get composer_snippet_plan_body =>
      'Outline an approach before touching code so the diff stays focused.';

  @override
  String get composer_snippet_plan_text =>
      'Please make a concise implementation plan before changing code.';

  @override
  String get composer_snippet_explain => 'Explain this';

  @override
  String get composer_snippet_explain_body =>
      'Walk through how the selected code works and point to the key files.';

  @override
  String get composer_snippet_explain_text =>
      'Please explain how this works and point me to the key files.';

  @override
  String get composer_status => 'Status';

  @override
  String get composer_status_context => 'Context';

  @override
  String get composer_status_cache => 'Cache hit';

  @override
  String get composer_status_throughput => 'Output tokens/sec';

  @override
  String get composer_status_running => 'Running';

  @override
  String get composer_status_session => 'Session';

  @override
  String get composer_status_not_reported => 'Not reported';

  @override
  String get composer_status_empty => 'No context breakdown was reported.';

  @override
  String get composer_status_loading => 'Loading context breakdown';

  @override
  String get composer_status_reset => 'Reset status bar';

  @override
  String get composer_resume_title => 'Resume a chat';

  @override
  String get composer_resume_search => 'Search titles and ids';

  @override
  String get composer_resume_empty => 'No chats match.';

  @override
  String get composer_resume_unavailable =>
      'This pane has no chat list to search.';

  @override
  String get composer_failure_retry => 'Retry';

  @override
  String composer_failure_retry_at(String time) {
    return 'Retry at $time';
  }

  @override
  String get composer_failure_compress => 'Compress';

  @override
  String get composer_failure_switch_model => 'Switch model';

  @override
  String composer_failure_switch_to(String model) {
    return 'Switch to $model';
  }

  @override
  String get composer_failure_new_chat => 'New chat';

  @override
  String get composer_failure_edit => 'Edit message';

  @override
  String get composer_failure_details => 'Details';

  @override
  String get composer_failure_hide_details => 'Hide details';

  @override
  String get composer_failure_copy => 'Copy diagnostics';

  @override
  String get composer_failure_account =>
      'The other fix is on the gateway account. This chat cannot do it.';

  @override
  String get composer_failure_account_only =>
      'This has to be fixed on the gateway account. This chat cannot do it.';

  @override
  String get composer_failure_confirm_compress =>
      'Compress this chat? The gateway will shorten the transcript.';

  @override
  String composer_failure_confirm_model(String model) {
    return 'Switch this chat to $model?';
  }

  @override
  String get composer_drop_attach => 'Drop to attach';

  @override
  String get composer_drop_folder_unsupported =>
      'Folders can\'t be attached. Drop the files instead.';

  @override
  String get composer_drop_reference => 'Drop to reference';

  @override
  String get composer_reference_copy => 'Copy reference';

  @override
  String get composer_reference_remove => 'Remove reference';

  @override
  String get composer_btw_usage =>
      'Usage: /btw <question> — answered from a snapshot of this conversation without interrupting it.';

  @override
  String get composer_background_usage =>
      'Usage: /background <prompt> — the task runs separately and the result comes back here.';

  @override
  String get composer_handoff_usage =>
      'Usage: /handoff <platform> — transfer this chat to that messaging platform.';

  @override
  String get composer_command_needs_session =>
      'This command needs an open chat.';

  @override
  String get composer_retry_not_found =>
      'This turn is not in the saved history, so Retry cannot replace it. Nothing was sent again. Edit the message and send it for another try.';

  @override
  String get composer_retry_unavailable =>
      'Retry cannot replace a turn on this connection, so nothing was sent again. Edit the message and send it for another try.';

  @override
  String get composer_failure_switch_no_retry =>
      'Switching changes the model only: this connection can\'t run the failed turn again. Send it again after switching.';

  @override
  String get composer_command_needs_gateway_session =>
      'This chat has no gateway session yet. Send a message first, then run the command again.';

  @override
  String get composer_side_question =>
      'btw — answering from a conversation snapshot';

  @override
  String composer_side_question_id(String id) {
    return 'btw $id — answering from a conversation snapshot';
  }

  @override
  String get composer_background_started =>
      'Background task started. You can keep chatting. The result will appear here.';

  @override
  String composer_background_started_id(String id) {
    return 'Background task $id started. You can keep chatting. The result will appear here.';
  }

  @override
  String composer_handoff_requested(String platform) {
    return 'Handoff to $platform requested.';
  }

  @override
  String composer_handoff_done(String platform) {
    return 'Handed this chat to $platform.';
  }

  @override
  String get composer_handoff_failed => 'Handoff failed.';

  @override
  String get composer_handoff_timeout =>
      'Handoff did not finish. It may still be running on the gateway.';

  @override
  String get composer_compress_done => 'Compressed this chat.';

  @override
  String get composer_file_missing => 'That file is not on this device.';

  @override
  String get composer_attach_busy =>
      'Attachments can be added when this reply finishes.';

  @override
  String get nextgen_toggle => 'NextGen interface';

  @override
  String get nextgen_toggle_subtitle =>
      'A new design with one sign-in, live chats and network discovery. Your gateways and chats are shared with this interface.';

  @override
  String get nextgen_single_login => 'Sign in with one login';

  @override
  String get nextgen_single_login_subtitle =>
      'Add a gateway with just its dashboard address and one sign-in.';

  @override
  String get ng_allow_this_command => 'Allow this command?';

  @override
  String ng_hermes_wants_to_run_this_with(Object tool) {
    return 'Hermes wants to run this with $tool.';
  }

  @override
  String get ng_hermes_wants_to_run_this => 'Hermes wants to run this.';

  @override
  String get ng_hermes_has_a_question => 'Hermes has a question';

  @override
  String get ng_hermes_has_questions => 'Hermes has questions';

  @override
  String get ng_password_for_sudo => 'Password for sudo';

  @override
  String get ng_hermes_needs_your_sudo_password_to =>
      'Hermes needs your sudo password to run this command.';

  @override
  String get ng_a_secret_value => 'A secret value';

  @override
  String ng_value_for(Object variable) {
    return 'Value for $variable';
  }

  @override
  String get ng_your_password_manager => 'your password manager';

  @override
  String ng_unlock(Object name) {
    return 'Unlock $name';
  }

  @override
  String ng_hermes_needs_unlocked_to_sign_in(Object name) {
    return 'Hermes needs $name unlocked to sign in for you.';
  }

  @override
  String get ng_sign_in_code => 'Sign-in code';

  @override
  String get ng_enter_the_sign_in_code => 'Enter the sign-in code.';

  @override
  String ng_enter_the_sign_in_code_for(Object site) {
    return 'Enter the sign-in code for $site.';
  }

  @override
  String get ng_save_a_login => 'Save a login?';

  @override
  String ng_save_your_login(Object site) {
    return 'Save your $site login?';
  }

  @override
  String ng_couldn_t_load_this_chat(Object error) {
    return 'Couldn\'t load this chat: $error';
  }

  @override
  String ng_live_updates_are_unavailable(Object error) {
    return 'Live updates are unavailable: $error';
  }

  @override
  String ng_preparing(Object name) {
    return 'preparing $name…';
  }

  @override
  String get ng_the_turn_failed => 'The turn failed.';

  @override
  String get ng_turn_changed =>
      'that turn already ended or a newer one started';

  @override
  String get ng_steer_rejected => 'the running turn didn\'t accept it';

  @override
  String get ng_turn_not_known_yet =>
      'the running turn isn\'t known yet; try again in a moment';

  @override
  String ng_couldn_t_stop(Object error) {
    return 'Couldn\'t stop: $error';
  }

  @override
  String get ng_server_access => 'Server access';

  @override
  String get ng_sign_in => 'Sign-in';

  @override
  String get ng_live_connection => 'Live connection';

  @override
  String get ng_check_that_tailscale_is_on_on =>
      'Check that Tailscale is on, on this phone and on the server.';

  @override
  String ng_check_that_tailscale_is_on_on_desktop(String device) {
    return 'Check that Tailscale is on, on this $device and on the server.';
  }

  @override
  String get ng_check_the_address_and_that_the =>
      'Check the address and that the proxy forwards to the dashboard.';

  @override
  String get ng_use_the_same_network_as_the =>
      'Use the same network as the server, and start the dashboard with --host 0.0.0.0 so other devices can reach it.';

  @override
  String get ng_check_the_address_vpn_or_tailscale =>
      'Check the address, VPN or Tailscale connection.';

  @override
  String get ng_misc_tailnet_not_running =>
      'Embedded Tailscale isn\'t running for this connection, so Ares didn\'t try the normal network. Start it again from Settings → Connections.';

  @override
  String get ng_not_checked_yet => 'Not checked yet.';

  @override
  String get ng_checking => 'Checking…';

  @override
  String ng_hermes_answers_at(Object version, Object address) {
    return 'Hermes $version answers at $address.';
  }

  @override
  String get ng_something_answered_but_not_a_hermes =>
      'Something answered, but not a Hermes dashboard.';

  @override
  String ng_something_answered_http_but_not_a(Object status) {
    return 'Something answered (HTTP $status), but not a Hermes dashboard.';
  }

  @override
  String get ng_use_the_dashboard_s_address_and =>
      'Use the dashboard\'s address and port (9119 by default), not the API server\'s.';

  @override
  String get ng_cloudflare_access_turned_the_service_token =>
      'Cloudflare Access turned the service token down.';

  @override
  String get ng_cloudflare_access_is_in_front_of =>
      'Cloudflare Access is in front of this address.';

  @override
  String get ng_check_the_service_token_and_its =>
      'Check the service token and its Service Auth policy.';

  @override
  String get ng_add_a_cloudflare_access_service_token =>
      'Add a Cloudflare Access service token for this address.';

  @override
  String get ng_the_server_asks_for_a_client =>
      'The server asks for a client certificate.';

  @override
  String get ng_pick_the_client_certificate_for_this =>
      'Pick the client certificate for this gateway, then test again.';

  @override
  String get ng_needs_server_access_first => 'Needs server access first.';

  @override
  String get ng_needs_a_sign_in_first => 'Needs a sign-in first.';

  @override
  String ng_signed_in_as(Object name) {
    return 'Signed in as $name.';
  }

  @override
  String get ng_this_dashboard_doesn_t_need_a =>
      'This dashboard doesn\'t need a sign-in.';

  @override
  String get ng_the_saved_sign_in_has_expired =>
      'The saved sign-in has expired.';

  @override
  String get ng_sign_in_again => 'Sign in again.';

  @override
  String get ng_too_many_sign_in_attempts => 'Too many sign-in attempts.';

  @override
  String get ng_wait_a_minute_then_check_again =>
      'Wait a minute, then check again.';

  @override
  String ng_the_gateway_answered(Object message) {
    return 'The gateway answered: $message.';
  }

  @override
  String get ng_sign_in_again_or_update_hermes =>
      'Sign in again, or update Hermes.';

  @override
  String ng_couldn_t_check_the_sign_in(Object error) {
    return 'Couldn\'t check the sign-in: $error';
  }

  @override
  String ng_the_gateway_wouldn_t_issue_a(Object message) {
    return 'The gateway wouldn\'t issue a chat ticket ($message).';
  }

  @override
  String get ng_the_chat_connection_opened_and_the =>
      'The chat connection opened and the gateway said it\'s ready.';

  @override
  String get ng_the_gateway_never_said_it_was =>
      'The gateway never said it was ready.';

  @override
  String get ng_check_that_the_agent_is_running =>
      'Check that the agent is running on the server.';

  @override
  String get ng_the_gateway_refused_the_chat_connection =>
      'The gateway refused the chat connection (HTTP 403).';

  @override
  String get ng_this_dashboard_has_no_chat_endpoint =>
      'This dashboard has no chat endpoint (/api/ws).';

  @override
  String ng_the_chat_connection_failed(Object detail) {
    return 'The chat connection failed: $detail';
  }

  @override
  String get ng_use_the_exact_address_the_dashboard =>
      'Use the exact address the dashboard is configured for.';

  @override
  String get ng_update_hermes => 'Update Hermes.';

  @override
  String get ng_make_sure_the_proxy_allows_websocket =>
      'Make sure the proxy allows WebSocket upgrades on /api/ws.';

  @override
  String get ng_offline => 'Offline';

  @override
  String get ng_connecting => 'Connecting…';

  @override
  String get ng_connected => 'Connected';

  @override
  String get ng_reconnecting => 'Reconnecting…';

  @override
  String get ng_signed_out => 'Signed out';

  @override
  String get ng_connection_failed => 'Connection failed';

  @override
  String get ng_rate_limited_by_gateway => 'Rate limited by gateway';

  @override
  String ng_couldn_t_open_the_chat_connection(Object message) {
    return 'Couldn\'t open the chat connection: $message';
  }

  @override
  String get ng_the_gateway_returned_no_websocket_ticket =>
      'The gateway returned no WebSocket ticket.';

  @override
  String get ng_connection_lost => 'Connection lost';

  @override
  String get ng_this_dashboard_has_no_chat_endpoint_2 =>
      'This dashboard has no chat endpoint (/api/ws). Update Hermes.';

  @override
  String get ng_the_gateway_refused_the_chat_connection_2 =>
      'The gateway refused the chat connection. Check that the address matches the dashboard\'s configured host and that embedded chat is enabled.';

  @override
  String ng_the_gateway_refused(Object method) {
    return 'The gateway refused $method.';
  }

  @override
  String ng_couldn_t_read_your_saved_gateways(Object error) {
    return 'Couldn\'t read your saved gateways: $error';
  }

  @override
  String get ng_applies_to_new_chats => 'Applies to new chats';

  @override
  String ng_couldn_t_change(Object label, Object error) {
    return 'Couldn\'t change $label: $error';
  }

  @override
  String get ng_capabilities => 'Capabilities';

  @override
  String get ng_skills => 'Skills';

  @override
  String get ng_toolsets => 'Toolsets';

  @override
  String get ng_search => 'Search';

  @override
  String get ng_couldn_t_load => 'Couldn\'t load';

  @override
  String get ng_try_again => 'Try again';

  @override
  String get ng_no_skills => 'No skills';

  @override
  String get ng_no_toolsets => 'No toolsets';

  @override
  String get ng_no_mcp_servers => 'No MCP servers';

  @override
  String get ng_that_file_is_too_large_to =>
      'That file is too large to be a certificate.';

  @override
  String ng_the_certificate_couldn_t_be_imported(Object error) {
    return 'The certificate couldn\'t be imported: $error';
  }

  @override
  String get ng_now_pick_its_private_key => 'Now pick its private key.';

  @override
  String get ng_now_pick_its_certificate => 'Now pick its certificate.';

  @override
  String get ng_that_file_isn_t_a_certificate =>
      'That file isn\'t a certificate or a private key.';

  @override
  String get ng_if_a_proxy_in_front_of =>
      'If a proxy in front of this address asks for a client certificate, pick it here so the test, the sign-in and the chat all present it.';

  @override
  String get ng_client_certificates_are_only_used_with =>
      'Client certificates are only used with https:// addresses.';

  @override
  String get ng_remove => 'Remove';

  @override
  String get ng_certificate_password => 'Certificate password';

  @override
  String get ng_importing => 'Importing…';

  @override
  String get ng_pick_certificate => 'Pick certificate';

  @override
  String get ng_pick_a_different_certificate => 'Pick a different certificate';

  @override
  String get ng_accepts_p12_pfx_or_pem_certificate =>
      'Accepts .p12/.pfx, or PEM certificate and key files. The key stays in this app\'s private storage.';

  @override
  String get ng_photos => 'Photos';

  @override
  String get ng_camera => 'Camera';

  @override
  String get ng_files => 'Files';

  @override
  String ng_you_can_attach_up_to_files(Object count) {
    return 'You can attach up to $count files.';
  }

  @override
  String ng_couldn_t_read(Object name) {
    return 'Couldn\'t read $name.';
  }

  @override
  String ng_couldn_t_prepare_that_file(Object error) {
    return 'Couldn\'t prepare that file: $error';
  }

  @override
  String get ng_hermes_is_still_working => 'Hermes is still working';

  @override
  String get ng_steer => 'Steer';

  @override
  String get ng_adds_this_to_the_running_turn =>
      'Adds this to the running turn at its next step';

  @override
  String get ng_queue => 'Queue';

  @override
  String get ng_sends_it_when_the_turn_finishes =>
      'Sends it when the turn finishes';

  @override
  String get ng_stop_and_send => 'Stop and send';

  @override
  String get ng_stops_the_turn_then_sends_this =>
      'Stops the turn, then sends this';

  @override
  String ng_dictation_stopped(Object message) {
    return 'Dictation stopped: $message';
  }

  @override
  String get ng_speech_recognition_isn_t_available =>
      'Speech recognition isn\'t available.';

  @override
  String get ng_working => 'Working';

  @override
  String get ng_ready => 'Ready';

  @override
  String get ng_chats => 'Chats';

  @override
  String get ng_new_chat => 'New chat';

  @override
  String get ng_usage => 'Usage';

  @override
  String get ng_rename_chat => 'Rename chat';

  @override
  String ng_couldn_t_rename(Object error) {
    return 'Couldn\'t rename: $error';
  }

  @override
  String get ng_this_chat => 'This chat';

  @override
  String get ng_input_tokens => 'Input tokens';

  @override
  String get ng_output_tokens => 'Output tokens';

  @override
  String get ng_reasoning_tokens => 'Reasoning tokens';

  @override
  String get ng_cache_reads => 'Cache reads';

  @override
  String get ng_api_calls => 'API calls';

  @override
  String get ng_cost => 'Cost';

  @override
  String get ng_context => 'Context';

  @override
  String get ng_your_sign_in_expired => 'Your sign-in expired.';

  @override
  String get ng_sign_in_2 => 'Sign in';

  @override
  String get ng_retry => 'Retry';

  @override
  String get ng_project_home => 'Home';

  @override
  String get ng_choose_project => 'Choose a project';

  @override
  String ng_project_cwd_fallback(String path) {
    return 'The project folder wasn\'t available, so this chat runs in $path.';
  }

  @override
  String get ng_project_create_uncertain =>
      'The gateway may have created this chat, but did not confirm it. Check Chats before starting another; this request will not be retried automatically.';

  @override
  String get ng_what_should_we_work_on => 'What should we work on?';

  @override
  String get ng_ask_hermes_anything_it_can_run =>
      'Ask Hermes anything. It can run tools, browse and work in your files on the server.';

  @override
  String ng_working_2(Object frame) {
    return 'Working · $frame';
  }

  @override
  String get ng_default_model => 'Default model';

  @override
  String get ng_listening => 'Listening…';

  @override
  String get ng_steer_or_queue_a_message => 'Steer or queue a message';

  @override
  String get ng_message_hermes => 'Message Hermes';

  @override
  String get ng_attach => 'Attach';

  @override
  String get ng_stop_dictation => 'Stop dictation';

  @override
  String get ng_dictate => 'Dictate';

  @override
  String get ng_stop => 'Stop';

  @override
  String get ng_send => 'Send';

  @override
  String ng_slash_command_alias(String alias, String command) {
    return '$alias is an alias of $command';
  }

  @override
  String get ng_slash_command_no_description => 'No description available.';

  @override
  String get ng_slash_command_arguments_options =>
      'Takes one option from a fixed list.';

  @override
  String get ng_slash_command_arguments_text => 'Takes text after the command.';

  @override
  String get ng_slash_command_arguments_mixed =>
      'Takes an option or text after the command.';

  @override
  String get ng_slash_command_sent_as_message =>
      'NextGen sends this to Hermes as a normal message; the command itself doesn\'t run.';

  @override
  String get ng_slash_command_output => 'Command output';

  @override
  String get ng_slash_command_running => 'Running command…';

  @override
  String get ng_slash_command_done => 'Done.';

  @override
  String ng_slash_command_failed(Object error) {
    return 'Couldn\'t run the command: $error';
  }

  @override
  String get ng_slash_command_refused => 'Hermes can\'t run this command here.';

  @override
  String get ng_slash_command_delivery_unknown =>
      'The command was sent but no reply came back. It may still be running on the gateway, so it wasn\'t sent again and your draft was kept.';

  @override
  String get ng_slash_command_nothing_running => 'Nothing is running.';

  @override
  String get ng_slash_discard =>
      'Drop turns lost when Hermes restarted so queued messages can continue';

  @override
  String get ng_slash_queue_usage =>
      'Type /queue followed by the message to queue.';

  @override
  String get ng_slash_discard_nothing => 'No lost turns need discarding.';

  @override
  String ng_slash_discard_done(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Discarded $count lost turns without running them again; queued messages can continue.',
      one:
          'Discarded 1 lost turn without running it again; queued messages can continue.',
    );
    return '$_temp0';
  }

  @override
  String get ng_steered => 'Steered';

  @override
  String get ng_copied => 'Copied';

  @override
  String ng_not_sent(Object reason) {
    return 'Not sent: $reason';
  }

  @override
  String get ng_thinking => 'Thinking…';

  @override
  String get ng_thought => 'Thought';

  @override
  String ng_used(Object name) {
    return 'Used $name';
  }

  @override
  String ng_used_tools(Object count) {
    return 'Used $count tools';
  }

  @override
  String get ng_copy => 'Copy';

  @override
  String get ng_read_aloud => 'Read aloud';

  @override
  String get ng_the_gateway_connection_dropped_try_again =>
      'The gateway connection dropped. Try again.';

  @override
  String get ng_allow_once => 'Allow once';

  @override
  String get ng_allow_until_sandbox_off => 'Until the sandbox is switched off';

  @override
  String get ng_folder_access => 'Folder access';

  @override
  String get ng_folder_access_unspecified =>
      'The gateway did not say whether this is read-only or read-write.';

  @override
  String get ng_folder_read_only => 'Read-only';

  @override
  String get ng_folder_read_write => 'Read and write';

  @override
  String get ng_website_access => 'Website access';

  @override
  String get ng_allow_for_this_chat => 'Allow for this chat';

  @override
  String get ng_always_allow => 'Always allow';

  @override
  String get ng_deny => 'Deny';

  @override
  String get ng_your_answer => 'Your answer';

  @override
  String get ng_or_type_an_answer => 'Or type an answer';

  @override
  String get ng_skip => 'Skip';

  @override
  String get ng_answer => 'Answer';

  @override
  String get ng_cancel => 'Cancel';

  @override
  String get ng_username_or_email => 'Username or email';

  @override
  String get ng_password => 'Password';

  @override
  String get ng_not_now => 'Not now';

  @override
  String get ng_save => 'Save';

  @override
  String get ng_enter_both_the_client_id_and =>
      'Enter both the Client ID and the Client Secret, or neither.';

  @override
  String get ng_enter_your_username_and_password =>
      'Enter your username and password.';

  @override
  String ng_couldn_t_save_the_sign_in(Object error) {
    return 'Couldn\'t save the sign-in: $error';
  }

  @override
  String get ng_wrong_username_or_password => 'Wrong username or password.';

  @override
  String get ng_too_many_attempts_wait_a_moment =>
      'Too many attempts. Wait a moment and try again.';

  @override
  String get ng_welcome_to_hermes => 'Welcome to Ares';

  @override
  String get ng_add_a_gateway => 'Add a gateway';

  @override
  String get ng_connect_to_your_hermes_agent_dashboard =>
      'Connect to your Hermes Agent dashboard. One address and one sign-in reach your chats, tools and settings. Nothing is sent until you sign in.';

  @override
  String get ng_connect_to_another_hermes_agent_dashboard =>
      'Connect to another Hermes Agent dashboard. You stay signed in to the ones you saved.';

  @override
  String get ng_dashboard_address => 'Dashboard address';

  @override
  String get ng_testing => 'Testing…';

  @override
  String get ng_test => 'Test';

  @override
  String get ng_where_your_hermes_dashboard_runs_lan =>
      'Where your hermes dashboard runs: LAN, Tailscale or HTTPS.';

  @override
  String get ng_find_on_my_network => 'Find on my network';

  @override
  String get ng_which_address_do_i_use => 'Which address do I use?';

  @override
  String get ng_behind_cloudflare_access => 'Behind Cloudflare Access?';

  @override
  String get ng_need_a_client_certificate => 'Need a client certificate?';

  @override
  String get ng_this_address_isn_t_private_and =>
      'This address isn\'t private and doesn\'t use https://, so your password and chats would cross the internet unencrypted. Use https://, Tailscale or your own network instead.';

  @override
  String get ng_continue_to_sign_in => 'Continue to sign in';

  @override
  String get ng_use_the_classic_interface_instead =>
      'Use the classic interface instead';

  @override
  String get ng_if_cloudflare_access_protects_this_address =>
      'If Cloudflare Access protects this address, create a service token in Cloudflare Zero Trust (Access, Service credentials) and add a Service Auth policy for it to the Access application.';

  @override
  String get ng_a_service_token_is_saved_for =>
      'A service token is saved for this address';

  @override
  String get ng_forget => 'Forget';

  @override
  String get ng_client_id => 'Client ID';

  @override
  String get ng_client_secret => 'Client Secret';

  @override
  String get ng_stored_encrypted_on_this_phone_and =>
      'Stored encrypted on this phone, and sent only to this address.';

  @override
  String ng_stored_encrypted_on_this_phone_and_desktop(String device) {
    return 'Stored encrypted on this $device, and sent only to this address.';
  }

  @override
  String get ng_hermes_is_reachable => 'Hermes is reachable';

  @override
  String ng_hermes_is_reachable_2(Object version) {
    return 'Hermes $version is reachable';
  }

  @override
  String get ng_sign_in_is_tested_next_then =>
      'Sign-in is tested next, then the chat';

  @override
  String get ng_agent_gateway => 'Agent gateway';

  @override
  String get ng_running => 'Running';

  @override
  String get ng_stopped => 'Stopped';

  @override
  String get ng_username_password => 'Username & password';

  @override
  String get ng_browser => 'Browser';

  @override
  String get ng_in_the_browser_sso => 'In the browser (SSO)';

  @override
  String get ng_profiles => 'Profiles';

  @override
  String get ng_this_dashboard_offers_neither_a_username =>
      'This dashboard offers neither a username/password provider nor browser sign-in. Update Hermes, or configure the username/password provider on the server.';

  @override
  String get ng_the_auth_gate_is_off_on =>
      'The auth gate is off on this dashboard. Anyone who can reach it can use your agent.';

  @override
  String get ng_couldn_t_reach_the_dashboard => 'Couldn\'t reach the dashboard';

  @override
  String ng_check_the_address_and_port_9119(Object reason) {
    return '$reason\n\nCheck the address and port (9119 by default). If the dashboard isn\'t running yet, run this on the server:\nhermes dashboard --host 0.0.0.0';
  }

  @override
  String get ng_that_isn_t_a_hermes_dashboard =>
      'That isn\'t a Hermes dashboard';

  @override
  String get ng_something_answered_but_not_a_hermes_2 =>
      'Something answered, but not a Hermes dashboard. Use the dashboard\'s address, not the API server\'s (port 8642).';

  @override
  String ng_something_answered_http_but_not_a_2(Object status) {
    return 'Something answered (HTTP $status), but not a Hermes dashboard. Use the dashboard\'s address, not the API server\'s (port 8642).';
  }

  @override
  String get ng_cloudflare_access_stopped_the_request =>
      'Cloudflare Access stopped the request';

  @override
  String ng_cloudflare_access_turned_down_the_service(Object status) {
    return 'Cloudflare Access turned down the service token (HTTP $status). Check the Client ID and Secret, and the Service Auth policy.';
  }

  @override
  String get ng_add_a_cloudflare_access_service_token_2 =>
      'Add a Cloudflare Access service token below, then test again.';

  @override
  String get ng_a_client_certificate_is_needed =>
      'A client certificate is needed';

  @override
  String get ng_this_server_asks_for_a_client =>
      'This server asks for a client certificate before it talks. Pick the one it gave you below, then test again.';

  @override
  String get ng_this_dashboard_doesn_t_ask_for =>
      'This dashboard doesn\'t ask for a sign-in.';

  @override
  String ng_use_the_dashboard_username_and_password(Object address) {
    return 'Use the dashboard username and password configured on $address, or sign in in your browser.';
  }

  @override
  String ng_use_the_dashboard_username_and_password_2(Object address) {
    return 'Use the dashboard username and password configured on $address.';
  }

  @override
  String ng_sign_in_to_in_your_browser(Object address) {
    return 'Sign in to $address in your browser, with the account its dashboard uses.';
  }

  @override
  String ng_gateway(Object address) {
    return 'Gateway $address';
  }

  @override
  String get ng_profile => 'Profile';

  @override
  String get ng_server_default => 'Server default';

  @override
  String get ng_continue => 'Continue';

  @override
  String get ng_username => 'Username';

  @override
  String get ng_signing_in => 'Signing in…';

  @override
  String get ng_waiting_for_the_browser => 'Waiting for the browser…';

  @override
  String get ng_sign_in_with_browser => 'Sign in with browser';

  @override
  String get ng_sign_in_use_default_browser =>
      'Use your default browser instead';

  @override
  String get ng_finish_signing_in_on_the_page =>
      'Finish signing in on the page that opened. Hermes comes back by itself when you\'re done.';

  @override
  String get ng_use_a_different_gateway => 'Use a different gateway';

  @override
  String get ng_same_wi_fi_or_local_network => 'Same Wi-Fi or local network';

  @override
  String get ng_use_the_server_s_local_address =>
      'Use the server\'s local address and port, like 192.168.1.20:9119. Start the dashboard with --host 0.0.0.0 so other devices can reach it.';

  @override
  String get ng_tailscale => 'Tailscale';

  @override
  String get ng_turn_on_tailscale_on_this_phone =>
      'Turn on Tailscale on this phone and use the server\'s Tailscale address, like 100.64.0.1:9119 or its .ts.net name. Works away from home too.';

  @override
  String ng_turn_on_tailscale_on_this_phone_desktop(String device) {
    return 'Turn on Tailscale on this $device and use the server\'s Tailscale address, like 100.64.0.1:9119 or its .ts.net name. Works away from home too.';
  }

  @override
  String get ng_use_your_https_address_when_the =>
      'Use your https:// address when the dashboard sits behind a proxy with a certificate. The proxy must also pass WebSocket upgrades on /api/ws.';

  @override
  String get ng_start_the_dashboard_on_the_server =>
      'Start the dashboard on the server:';

  @override
  String get ng_enter_a_port_from_1_to => 'Enter a port from 1 to 65535.';

  @override
  String get ng_looks_for_hermes_dashboards_on_port =>
      'Looks for Hermes dashboards on port 9119 on this Wi-Fi network, and checks the computers you have already saved.';

  @override
  String ng_looks_for_hermes_dashboards_on_ports(Object port) {
    return 'Looks for Hermes dashboards on ports 9119 and $port on this Wi-Fi network, and checks the computers you have already saved.';
  }

  @override
  String get ng_other_port_optional => 'Other port (optional)';

  @override
  String get ng_no_dashboards_answered_start_one_with =>
      'No dashboards answered. Start one with hermes dashboard --host 0.0.0.0, or type its address.';

  @override
  String get ng_using_tailscale_or_a_vpn_those =>
      'Using Tailscale or a VPN? Those networks cannot be searched. Type the computer\'s 100.x address or its .ts.net name instead.';

  @override
  String get ng_search_again => 'Search again';

  @override
  String get ng_insights => 'Insights';

  @override
  String get ng_couldn_t_load_insights => 'Couldn\'t load insights';

  @override
  String get ng_sessions => 'Sessions';

  @override
  String get ng_tokens => 'Tokens';

  @override
  String get ng_est_cost => 'Est. cost';

  @override
  String get ng_daily_tokens => 'Daily tokens';

  @override
  String get ng_models => 'Models';

  @override
  String get ng_tools => 'Tools';

  @override
  String get ng_hermes_is_waiting_for_you => 'Hermes is waiting for you.';

  @override
  String get ng_hermes_replied => 'Hermes replied';

  @override
  String get ng_the_turn_finished => 'The turn finished.';

  @override
  String get ng_off => 'Off';

  @override
  String get ng_minimal => 'Minimal';

  @override
  String get ng_low => 'Low';

  @override
  String get ng_medium => 'Medium';

  @override
  String get ng_high => 'High';

  @override
  String get ng_extra_high => 'Extra high';

  @override
  String get ng_max => 'Max';

  @override
  String get ng_ultra => 'Ultra';

  @override
  String get ng_default => 'Default';

  @override
  String ng_couldn_t_switch_model(Object error) {
    return 'Couldn\'t switch model: $error';
  }

  @override
  String get ng_model => 'Model';

  @override
  String get ng_thinking_2 => 'Thinking';

  @override
  String get ng_wheel_providers_hint => 'Swipe sideways · Tap a provider';

  @override
  String get ng_wheel_models_hint => 'Swipe sideways · Tap a model to select';

  @override
  String get ng_highlight_replies => 'Highlight chats with replies';

  @override
  String get ng_highlight_replies_hint =>
      'Highlight unread replies and updates. Requests for input or approval and running indicators stay visible.';

  @override
  String get ng_render_typeset_maths => 'Typeset maths (LaTeX)';

  @override
  String get ng_render_typeset_maths_hint =>
      'Show \$…\$ and \$\$…\$\$ in replies as formatted equations. Off shows the source as written.';

  @override
  String get ng_render_session_links => 'Open session links in chat';

  @override
  String get ng_render_session_links_hint =>
      'Make @session: mentions and session links in replies tappable. They open only on this gateway and profile.';

  @override
  String ng_render_session_other_profile(String profile) {
    return 'This session is in the $profile profile. Switch to that profile to open it.';
  }

  @override
  String get ng_render_session_not_available =>
      'This session isn\'t available yet. If it\'s still running, try again when it finishes.';

  @override
  String get ng_scroll_reply_start_title =>
      'Keep the start of new replies in view';

  @override
  String get ng_scroll_reply_start_hint =>
      'While a reply streams, stop following it once its first line reaches the top, so it reads from the start. Off follows replies to the end.';

  @override
  String get ng_bubbles_title => 'Agent bubbles';

  @override
  String get ng_bubbles_subtitle =>
      'Show floating bubbles for pinned agents when Ares is minimised. Tap a bubble to open a quick chat over other apps.';

  @override
  String get ng_bubbles_none_pinned =>
      'No agents pinned yet. Pin agents from the Agents menu to show them as bubbles.';

  @override
  String ng_bubbles_pinned_count(int count, int max) {
    return 'Pinned bubbles ($count/$max)';
  }

  @override
  String get ng_bubbles_android_allowed =>
      'Android Bubbles are allowed for Ares.';

  @override
  String get ng_bubbles_android_allow =>
      'Allow Bubbles in Android notification settings so pinned agents can float over other apps.';

  @override
  String get ng_bubbles_android_settings => 'Bubble settings';

  @override
  String get ng_bubbles_hide => 'Hide bubbles';

  @override
  String get ng_bubbles_working => 'Working…';

  @override
  String get ng_bubbles_open_in_ares => 'Open in Ares';

  @override
  String get ng_bubbles_collapse => 'Collapse';

  @override
  String ng_bubbles_start_chat(String name) {
    return 'Start a quick chat with $name';
  }

  @override
  String ng_bubbles_message_hint(String name) {
    return 'Message $name…';
  }

  @override
  String get ng_bubbles_send => 'Send';

  @override
  String get ng_bubbles_pin => 'Pin as bubble';

  @override
  String get ng_bubbles_unpin => 'Unpin bubble';

  @override
  String ng_bubbles_pin_limit(int max) {
    return 'You can pin up to $max agent bubbles.';
  }

  @override
  String ng_bubbles_pinned_toast(String name) {
    return '$name pinned to agent bubbles';
  }

  @override
  String ng_bubbles_unpinned_toast(String name) {
    return '$name unpinned from agent bubbles';
  }

  @override
  String get ng_bubbles_not_connected => 'Not connected to a Hermes gateway.';

  @override
  String get ng_bubbles_turn_failed => 'The turn failed';

  @override
  String get ng_wheel_model_picker => 'Wheel model picker';

  @override
  String get ng_wheel_model_picker_summary =>
      'Spin through connected providers and their models. Turn off for the classic list.';

  @override
  String get ng_search_models => 'Search models';

  @override
  String get ng_no_models_match => 'No models match these filters.';

  @override
  String get privacy_policy => 'Privacy policy';

  @override
  String get report_ai_output => 'Report AI output';

  @override
  String ng_couldn_t_load_models(Object error) {
    return 'Couldn\'t load models: $error';
  }

  @override
  String get ng_no_providers_are_set_up_on =>
      'No providers are set up on this gateway yet.';

  @override
  String get ng_starred => 'Starred';

  @override
  String get ng_recent => 'Recent';

  @override
  String get ng_more => 'More';

  @override
  String get ng_more_search => 'Search More';

  @override
  String get ng_more_search_empty => 'No matching items';

  @override
  String get ng_history_line => 'History line';

  @override
  String get ng_history_line_right => 'Right';

  @override
  String get ng_history_line_left => 'Left';

  @override
  String get ng_archived_chats => 'Archived chats';

  @override
  String get ng_projects => 'Projects';

  @override
  String get ng_chats_grouped_by_project_and_workspace =>
      'Chats grouped by project and workspace';

  @override
  String get ng_agent => 'Agent';

  @override
  String get ng_memory => 'Memory';

  @override
  String get ng_what_hermes_remembers_about_you =>
      'What Hermes remembers about you';

  @override
  String get ng_skills_library => 'Skills library';

  @override
  String get ng_browse_and_read_installed_skills =>
      'Browse and read installed skills';

  @override
  String get ng_cron_editor => 'Cron editor';

  @override
  String get ng_edit_schedules_prompts_and_delivery =>
      'Edit schedules, prompts and delivery';

  @override
  String get ng_config_file => 'Config file';

  @override
  String get ng_edit_config_yaml_on_the_gateway =>
      'Edit config.yaml on the gateway';

  @override
  String get ng_models_and_providers => 'Models and providers';

  @override
  String get ng_model_management => 'Model management';

  @override
  String get ng_default_fallback_and_auxiliary_models =>
      'Default, fallback and auxiliary models';

  @override
  String get ng_provider_sign_in => 'Provider sign-in';

  @override
  String get ng_connect_provider_accounts_with_oauth =>
      'Connect provider accounts with OAuth';

  @override
  String get ng_nous_portal => 'Nous Portal';

  @override
  String get ng_subscription_credits_and_usage =>
      'Subscription, credits and usage';

  @override
  String get ng_interface => 'Interface';

  @override
  String get ng_switch_to_the_classic_interface =>
      'Switch to the classic interface';

  @override
  String get ng_turns_nextgen_off_you_can_turn =>
      'Turns NextGen off. You can turn it back on in Settings.';

  @override
  String get ng_restored => 'Restored';

  @override
  String get ng_archived => 'Archived';

  @override
  String get ng_couldn_t_load_archived_chats => 'Couldn\'t load archived chats';

  @override
  String get ng_nothing_archived => 'Nothing archived';

  @override
  String get ng_restore => 'Restore';

  @override
  String get ng_saved_new_chats_use_it => 'Saved. New chats use it.';

  @override
  String ng_couldn_t_save(Object error) {
    return 'Couldn\'t save: $error';
  }

  @override
  String get ng_saving => 'Saving…';

  @override
  String ng_today(Object time) {
    return 'Today $time';
  }

  @override
  String get ng_mon => 'Mon';

  @override
  String get ng_tue => 'Tue';

  @override
  String get ng_wed => 'Wed';

  @override
  String get ng_thu => 'Thu';

  @override
  String get ng_fri => 'Fri';

  @override
  String get ng_sat => 'Sat';

  @override
  String get ng_sun => 'Sun';

  @override
  String get ng_scheduled => 'Scheduled';

  @override
  String get ng_new_job => 'New job';

  @override
  String get ng_couldn_t_load_scheduled_jobs => 'Couldn\'t load scheduled jobs';

  @override
  String get ng_nothing_scheduled => 'Nothing scheduled';

  @override
  String get ng_ask_hermes_to_do_something_on =>
      'Ask Hermes to do something on a schedule, or add a job here.';

  @override
  String get ng_active => 'Active';

  @override
  String get ng_paused => 'Paused';

  @override
  String ng_next(Object when) {
    return 'Next $when';
  }

  @override
  String ng_last(Object when) {
    return 'Last $when';
  }

  @override
  String ng_last_2(Object when, Object result) {
    return 'Last $when · $result';
  }

  @override
  String ng_job(Object id) {
    return 'Job $id';
  }

  @override
  String get ng_delete => 'Delete';

  @override
  String get ng_delete_this_job => 'Delete this job?';

  @override
  String get ng_it_stops_running_past_runs_stay =>
      'It stops running. Past runs stay in your chats.';

  @override
  String ng_next_run(Object when) {
    return 'Next run $when';
  }

  @override
  String ng_delivers_to(Object target) {
    return 'Delivers to $target';
  }

  @override
  String get ng_run_now => 'Run now';

  @override
  String get ng_started => 'Started';

  @override
  String get ng_pause => 'Pause';

  @override
  String get ng_resume => 'Resume';

  @override
  String get ng_resumed => 'Resumed';

  @override
  String get ng_prompt => 'Prompt';

  @override
  String get ng_runs => 'Runs';

  @override
  String get ng_no_runs_yet => 'No runs yet.';

  @override
  String get ng_enter_a_schedule_and_a_prompt =>
      'Enter a schedule and a prompt.';

  @override
  String get ng_name_optional => 'Name (optional)';

  @override
  String get ng_schedule => 'Schedule';

  @override
  String get ng_every_1h_0_9_or_30m => 'every 1h, 0 9 * * *, or 30m';

  @override
  String get ng_create => 'Create';

  @override
  String get ng_unpin => 'Unpin';

  @override
  String get ng_pin => 'Pin';

  @override
  String get ng_rename => 'Rename';

  @override
  String get ng_archive => 'Archive';

  @override
  String get ng_delete_this_chat => 'Delete this chat?';

  @override
  String get ng_it_is_removed_from_the_gateway =>
      'It is removed from the gateway for every device.';

  @override
  String get ng_search_chats => 'Search chats';

  @override
  String get ng_pinned => 'Pinned';

  @override
  String get ng_no_chats_match => 'No chats match.';

  @override
  String get ng_no_chats_yet => 'No chats yet.';

  @override
  String get ng_nothing_is_running => 'Nothing is running.';

  @override
  String get ng_nothing_is_waiting_on_you => 'Nothing is waiting on you.';

  @override
  String get ng_settings => 'Settings';

  @override
  String get ng_all => 'All';

  @override
  String ng_needs_you(Object count) {
    return 'Needs you · $count';
  }

  @override
  String get ng_needs_you_2 => 'Needs you';

  @override
  String get ng_gateways => 'Gateways';

  @override
  String ng_classic_connection(Object address) {
    return '$address · classic connection';
  }

  @override
  String get ng_gateway_2 => 'Gateway';

  @override
  String get ng_signed_in => 'Signed in';

  @override
  String get ng_classic_connection_2 => 'Classic connection';

  @override
  String get ng_in_the_browser => 'In the browser';

  @override
  String ng_in_the_browser_as(Object name) {
    return 'In the browser as $name';
  }

  @override
  String get ng_not_required => 'Not required';

  @override
  String get ng_test_connection => 'Test connection';

  @override
  String get ng_sign_in_again_2 => 'Sign in again';

  @override
  String get ng_sign_out => 'Sign out';

  @override
  String get ng_saved_gateways => 'Saved gateways';

  @override
  String get ng_in_use => 'In use';

  @override
  String get ng_appearance => 'Appearance';

  @override
  String get ng_theme => 'Theme';

  @override
  String get ng_system => 'System';

  @override
  String get ng_light => 'Light';

  @override
  String get ng_dark => 'Dark';

  @override
  String get ng_accent => 'Accent';

  @override
  String get ng_misc_accent_match_system => 'Match system';

  @override
  String get ng_misc_accent_match_system_unavailable =>
      'Match system isn\'t available here: this device doesn\'t share a system colour, so the default accent is used.';

  @override
  String get ng_pure_black => 'Pure black';

  @override
  String get ng_dark_theme_uses_true_black_oled =>
      'Dark theme uses true black (OLED)';

  @override
  String get ng_glow => 'Glow';

  @override
  String get ng_soft_accent_light_behind_each_screen =>
      'Soft accent light behind each screen';

  @override
  String get ng_the_new_interface_turn_off_to =>
      'The new interface. Turn off to go back to the classic one; your gateways and chats are shared.';

  @override
  String get ng_more_settings => 'More settings';

  @override
  String get ng_voice_notifications_language_backups_and_the =>
      'Voice, notifications, language, backups and the gateway\'s config';

  @override
  String get ng_licences => 'Licences';

  @override
  String ng_sign_out_of(Object name) {
    return 'Sign out of $name?';
  }

  @override
  String get ng_this_gateway_and_its_saved_sign =>
      'This gateway and its saved sign-in are removed from this phone, in both interfaces. Your chats stay on the gateway.';

  @override
  String ng_this_gateway_and_its_saved_sign_desktop(String device) {
    return 'This gateway and its saved sign-in are removed from this $device, in both interfaces. Your chats stay on the gateway.';
  }

  @override
  String get ng_password_or_browser => 'Password or browser';

  @override
  String get ng_unsupported => 'Unsupported';

  @override
  String get ng_background_task_finished => 'Background task finished';

  @override
  String get ng_background_process_finished => 'Background process finished';

  @override
  String get ng_system_message => 'System message';

  @override
  String get ng_summary => 'Summary';

  @override
  String get classic_interface_only => 'Classic interface only';

  @override
  String get classic_only_settings_hint =>
      'Sections marked Classic interface only change the classic look and chat, not NextGen. NextGen has its own appearance options in its Settings.';

  @override
  String get attachment_preview_too_large =>
      'Too large to preview here. Save or Share downloads it to your phone (up to 1 GB).';

  @override
  String attachment_preview_too_large_desktop(String device) {
    return 'Too large to preview here. Save or Share downloads it to this $device (up to 1 GB).';
  }

  @override
  String get attachment_over_phone_limit =>
      'This file is over 1 GB and exceeds the download limit. Open the dashboard to download it.';

  @override
  String attachment_downloading_percent(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String attachment_downloading_mb(int megabytes) {
    return 'Downloading… $megabytes MB';
  }

  @override
  String ng_attachment_too_large_for_gateway(String name) {
    return '$name is larger than 12 MB, the most this gateway takes. Update Hermes to send files up to 100 MB.';
  }

  @override
  String ng_couldn_t_upload(String name) {
    return 'Couldn\'t upload $name.';
  }

  @override
  String ng_uploading_percent(int percent) {
    return 'Uploading… $percent%';
  }

  @override
  String get ng_show_tasks => 'Show tasks';

  @override
  String get ng_hide_tasks => 'Hide tasks';

  @override
  String get ng_goal => 'Goal';

  @override
  String get ng_loop => 'Loop';

  @override
  String get ng_heartbeat => 'Heartbeat';

  @override
  String get ng_goal_working => 'Working';

  @override
  String get ng_goal_waiting => 'Waiting';

  @override
  String get ng_goal_blocked => 'Blocked';

  @override
  String get ng_goal_done => 'Done';

  @override
  String ng_goal_turns_of(int used, int max) {
    return '$used of $max turns';
  }

  @override
  String ng_goal_turn(int used) {
    return 'turn $used';
  }

  @override
  String get ng_loop_held => 'Held for goal';

  @override
  String get ng_loop_finished => 'Finished';

  @override
  String get ng_loop_running => 'Running';

  @override
  String ng_loop_runs_of(int fired, int times) {
    return '$fired of $times runs';
  }

  @override
  String ng_loop_runs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count runs',
      one: '1 run',
    );
    return '$_temp0';
  }

  @override
  String ng_loop_next(String time) {
    return 'next $time';
  }

  @override
  String get ng_loop_due_now => 'due now';

  @override
  String ng_every_seconds(int seconds) {
    return 'every $seconds s';
  }

  @override
  String ng_every_minutes(int minutes) {
    return 'every $minutes min';
  }

  @override
  String ng_every_hours(int hours) {
    return 'every $hours h';
  }

  @override
  String ng_every_hours_minutes(int hours, int minutes) {
    return 'every $hours h $minutes min';
  }

  @override
  String ng_heartbeat_fired(int count) {
    return '$count fired';
  }

  @override
  String ng_heartbeat_last_fired(String time) {
    return 'Last fired at $time';
  }

  @override
  String ng_wait_until(String time) {
    return 'Waiting until $time';
  }

  @override
  String get ng_wait_resume => 'Waiting to resume';

  @override
  String get ng_wait_other_chat => 'Waiting on another chat';

  @override
  String ng_wait_process(String pid) {
    return 'Waiting on process $pid';
  }

  @override
  String get ng_control_open => 'Open goal and automation';

  @override
  String get ng_control_title => 'Goal and automation';

  @override
  String get ng_control_subtitle =>
      'What this chat is working toward, and what runs on its own.';

  @override
  String get ng_contract_outcome => 'Outcome';

  @override
  String get ng_contract_verification => 'Verification';

  @override
  String get ng_contract_constraints => 'Constraints';

  @override
  String get ng_contract_boundaries => 'Boundaries';

  @override
  String get ng_contract_stop_when => 'Stop when';

  @override
  String get ng_subgoals => 'Sub-goals';

  @override
  String get ng_subgoal_add_placeholder => 'Add a sub-goal';

  @override
  String get ng_add => 'Add';

  @override
  String get ng_subgoal_remove => 'Remove sub-goal';

  @override
  String get ng_goal_checks => 'Checks';

  @override
  String get ng_gate_not_run => 'Not run yet';

  @override
  String ng_gate_attempts(int attempts, int tries) {
    return '$attempts of $tries attempts';
  }

  @override
  String ng_gate_exit(int code) {
    return 'exit $code';
  }

  @override
  String get ng_resume_now => 'Resume now';

  @override
  String get ng_goal_clear => 'Clear goal';

  @override
  String get ng_goal_clear_title => 'Clear this goal?';

  @override
  String get ng_goal_clear_message =>
      'The agent stops working toward it. Its sub-goals and checks go with it.';

  @override
  String get ng_subgoal_remove_title => 'Remove this sub-goal?';

  @override
  String ng_subgoal_remove_message(String text) {
    return '\"$text\" will no longer be part of the goal.';
  }

  @override
  String get ng_subgoals_clear_title => 'Clear all sub-goals?';

  @override
  String get ng_subgoals_clear_message =>
      'The goal keeps its title but loses all of its sub-goals.';

  @override
  String get ng_clear_all => 'Clear all';

  @override
  String get ng_clear => 'Clear';

  @override
  String get ng_dismiss => 'Dismiss';

  @override
  String get ng_loop_stop_title => 'Stop this loop?';

  @override
  String get ng_heartbeat_clear_title => 'Clear this heartbeat?';

  @override
  String get ng_wont_fire_again => 'It won\'t fire again.';

  @override
  String get ng_loop_self_paced => 'Self-paced';

  @override
  String ng_loop_until(String condition) {
    return 'Until: $condition';
  }

  @override
  String get ng_loop_waits_for_goal => 'Waits while the goal is working.';

  @override
  String get ng_loop_awaiting_reply => 'Waiting for the agent\'s reply.';

  @override
  String ng_loop_stopped_reason(String reason) {
    return 'Stopped: $reason';
  }

  @override
  String get ng_hide_subagents => 'Hide subagents';

  @override
  String get ng_show_subagents => 'Show subagents';

  @override
  String get ng_subagent => 'Subagent';

  @override
  String get ng_subagent_queued => 'Queued';

  @override
  String get ng_subagent_starting => 'Starting…';

  @override
  String get ng_cards_subagent_status_unverified =>
      'Finished · status unverified, live status unavailable';

  @override
  String get ng_subagent_running => 'Running';

  @override
  String get ng_subagent_done => 'Done';

  @override
  String get ng_subagent_failed => 'Failed';

  @override
  String get ng_subagent_stopped => 'Stopped';

  @override
  String get ng_subagent_stop => 'Stop subagent';

  @override
  String ng_subagent_tools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tools',
      one: '1 tool',
    );
    return '$_temp0';
  }

  @override
  String get ng_mark_as_read => 'Mark as read';

  @override
  String get ng_mark_as_unread => 'Mark as unread';

  @override
  String ng_chats_unread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Chats, $count unread',
      one: 'Chats, 1 unread',
    );
    return '$_temp0';
  }

  @override
  String get ng_unread_finished => 'Finished, unread reply';

  @override
  String get ng_unread_updates => 'Running, unread updates';

  @override
  String get ng_notifications => 'Notifications';

  @override
  String get ng_notifications_hint =>
      'Replies and requests while Ares is in the background';

  @override
  String get ng_notify_replies => 'Replies';

  @override
  String get ng_notify_replies_hint =>
      'When a turn finishes or fails in the open chat';

  @override
  String get ng_notify_requests => 'Approvals and questions';

  @override
  String get ng_notify_requests_hint =>
      'A heads-up when the agent waits on you, with Allow once and Deny';

  @override
  String get ng_keep_running => 'Stay connected while a reply runs';

  @override
  String get ng_keep_running_hint =>
      'Keeps the connection open in the background until the reply finishes, with a quiet notification';

  @override
  String get ng_misc_push_shortcut_title => 'Notifications when Ares is closed';

  @override
  String get ng_misc_push_shortcut_hint =>
      'The switch above only keeps a reply you started running. To be notified after Ares is closed, set up server push under Notifications.';

  @override
  String get ng_battery_settings => 'Battery optimisation';

  @override
  String get ng_battery_settings_hint =>
      'Let Ares run in the background so notifications arrive on time';

  @override
  String get ng_send_test_notification => 'Send a test notification';

  @override
  String get ng_test_notification_title => 'Ares notifications work';

  @override
  String get ng_test_notification_body =>
      'Replies and requests will show up like this.';

  @override
  String get ng_test_notification_sent => 'Test notification sent';

  @override
  String get ng_notifications_blocked =>
      'Notifications are blocked. Allow them in Android settings.';

  @override
  String get ng_notifications_off_hint =>
      'Notifications are off, so nothing is posted while Ares is in the background.';

  @override
  String get ng_insights_building =>
      'Building the report. A long period can take up to a minute the first time.';

  @override
  String get ng_insights_timed_out =>
      'The gateway took too long to build this report. Try again, or pick a shorter period.';

  @override
  String get ng_dock_goal_active => 'Goal active';

  @override
  String get ng_dock_goal_paused => 'Goal paused';

  @override
  String get ng_dock_goal_waiting => 'Goal waiting';

  @override
  String get ng_dock_goal_blocked => 'Goal blocked';

  @override
  String get ng_dock_goal_done => 'Goal done';

  @override
  String ng_dock_turn_of(int used, int max) {
    return 'Turn $used/$max';
  }

  @override
  String ng_dock_turn(int used) {
    return 'Turn $used';
  }

  @override
  String ng_dock_subagents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Subagents',
      one: '1 Subagent',
    );
    return '$_temp0';
  }

  @override
  String ng_dock_subagents_done(int count) {
    return '$count done';
  }

  @override
  String ng_dock_tasks(int done, int total) {
    return 'Tasks $done/$total';
  }

  @override
  String ng_dock_previous_tasks(int done, int total) {
    return 'Previous tasks $done/$total';
  }

  @override
  String get ng_dock_manage => 'Manage';

  @override
  String get ng_recent_notifications => 'Recent notifications';

  @override
  String get ng_recent_notifications_hint =>
      'What Ares tried to post and whether Android showed it';

  @override
  String get ng_recent_notifications_empty =>
      'Nothing yet. Attempts appear here once a reply, question or failure would notify you.';

  @override
  String get ng_notify_permission_granted => 'Permission granted';

  @override
  String get ng_notify_permission_denied => 'Permission denied';

  @override
  String get ng_notify_master_on => 'Notifications on';

  @override
  String get ng_notify_master_off => 'Notifications off';

  @override
  String get ng_models_default => 'Default model';

  @override
  String get ng_models_change => 'Change';

  @override
  String get ng_models_custom_endpoint =>
      'Runs on a custom endpoint. Change it on the gateway.';

  @override
  String get ng_models_context_window => 'Context window';

  @override
  String ng_models_token_count(String count) {
    return '$count tokens';
  }

  @override
  String ng_models_context_override(String count) {
    return 'Set on the gateway. Auto-detected: $count tokens.';
  }

  @override
  String get ng_models_max_output => 'Max output';

  @override
  String get ng_models_input_price => 'Input price';

  @override
  String get ng_models_output_price => 'Output price';

  @override
  String get ng_models_cache_price => 'Cached input price';

  @override
  String ng_models_per_million(String price) {
    return '$price per 1M tokens';
  }

  @override
  String ng_models_price_pair(String input, String output) {
    return '$input in · $output out per 1M tokens';
  }

  @override
  String get ng_models_free => 'Free';

  @override
  String get ng_models_vision => 'Vision';

  @override
  String get ng_models_reasoning => 'Reasoning';

  @override
  String get ng_models_fast => 'Fast mode';

  @override
  String get ng_models_in_use => 'In use';

  @override
  String ng_models_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count models',
      one: '$count model',
    );
    return '$_temp0';
  }

  @override
  String get ng_models_rate_limited => 'Rate-limited';

  @override
  String get ng_models_plan_locked => 'Not on your plan';

  @override
  String get ng_models_unsaved => 'Unsaved changes';

  @override
  String get ng_models_discard => 'Discard';

  @override
  String get ng_models_aux_hint =>
      'Helper tasks use the default model unless you give them their own.';

  @override
  String get ng_models_uses_default => 'Uses the default model';

  @override
  String get ng_models_thinking_level => 'Thinking level';

  @override
  String get ng_models_providers => 'Providers';

  @override
  String get ng_models_saved => 'Saved';

  @override
  String get ng_aux_vision => 'Vision';

  @override
  String get ng_aux_vision_hint => 'Reads images and screenshots';

  @override
  String get ng_aux_compression => 'Compression';

  @override
  String get ng_aux_compression_hint =>
      'Shortens a long chat so it fits the context window';

  @override
  String get ng_aux_approval => 'Approval';

  @override
  String get ng_aux_approval_hint =>
      'Decides whether a command is safe to run without asking';

  @override
  String get ng_aux_mcp => 'MCP';

  @override
  String get ng_aux_mcp_hint => 'Chooses which MCP tools to use';

  @override
  String get ng_aux_title_generation => 'Chat titles';

  @override
  String get ng_aux_title_generation_hint => 'Names new chats';

  @override
  String get ng_aux_review => 'Review';

  @override
  String get ng_aux_review_hint => 'Reviews work when you run /review';

  @override
  String get ng_aux_voice_chat => 'Voice chat';

  @override
  String get ng_aux_voice_chat_hint => 'Replies in voice mode';

  @override
  String get ng_aux_triage_specifier => 'Triage';

  @override
  String get ng_aux_triage_specifier_hint =>
      'Expands a one-line Kanban card into a spec';

  @override
  String get ng_aux_kanban_decomposer => 'Kanban breakdown';

  @override
  String get ng_aux_kanban_decomposer_hint =>
      'Splits a Kanban card into smaller tasks';

  @override
  String get ng_aux_profile_describer => 'Profile descriptions';

  @override
  String get ng_aux_profile_describer_hint =>
      'Writes each profile\'s short description';

  @override
  String get ng_aux_curator => 'Curator';

  @override
  String get ng_aux_curator_hint => 'Reviews how skills are used';

  @override
  String get appearance_save_failed => 'Could not save this change.';

  @override
  String get appearance_keep_which_theme => 'Keep which theme?';

  @override
  String get appearance_tour_back => 'Back';

  @override
  String get appearance_tour_finish => 'Finish';

  @override
  String get appearance_tour_next => 'Next';

  @override
  String get appearance_tour_close => 'Close tour';

  @override
  String get appearance_dismiss_tip => 'Dismiss tip';

  @override
  String get appearance_search_settings => 'Search settings';

  @override
  String get appearance_search_show => 'Show';

  @override
  String get appearance_no_matching_setting => 'No matching setting.';

  @override
  String get appearance_replay_tour => 'Replay tour';

  @override
  String get appearance_show_tips_again => 'Show tips again';

  @override
  String get appearance_window_translucency_unavailable =>
      'Window translucency is not available on this host. Linux cannot provide it, and the Apple and Windows runners paint an opaque Flutter view.';

  @override
  String get appearance_imported_themes => 'Imported themes';

  @override
  String get appearance_import_theme_file => 'Import theme file';

  @override
  String get appearance_remove_theme => 'Remove theme';

  @override
  String get appearance_chat_font => 'Chat font';

  @override
  String get appearance_terminal_font => 'Terminal font';

  @override
  String get appearance_font_platform => 'Platform';

  @override
  String get appearance_automatic => 'Automatic';

  @override
  String get appearance_force_left_to_right => 'Force left to right';

  @override
  String get appearance_force_right_to_left => 'Force right to left';

  @override
  String get appearance_user_bubble_opacity => 'User bubble opacity';

  @override
  String get appearance_inline_embeds => 'Inline embeds';

  @override
  String get appearance_inline_embeds_hint =>
      'Rich previews load from third-party sites (YouTube, X, …). Ask shows a placeholder until you allow each one; Always loads them automatically; Off keeps plain links.';

  @override
  String get appearance_embeds_ask => 'Ask';

  @override
  String get appearance_embeds_always => 'Always';

  @override
  String get appearance_embeds_off => 'Off';

  @override
  String appearance_embeds_reset(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reset $count allowed services',
      one: 'Reset 1 allowed service',
    );
    return '$_temp0';
  }

  @override
  String get appearance_embed_load => 'Load';

  @override
  String appearance_embed_always_allow(String service) {
    return 'Always allow $service';
  }

  @override
  String get appearance_embed_loading => 'Loading preview…';

  @override
  String appearance_embed_image_failed(String host) {
    return 'Couldn\'t load the image from $host. Tap to open it.';
  }

  @override
  String get appearance_embed_preview_unavailable => 'Preview unavailable';

  @override
  String get appearance_emoji_reactions => 'Emoji reactions';

  @override
  String get appearance_celebration_hearts => 'Celebration hearts';

  @override
  String get appearance_celebration_hearts_hint =>
      'A heart plays when a reply arrives while you were away.';

  @override
  String get appearance_pop_out_companion => 'Pop out companion';

  @override
  String get appearance_mosskip => 'Mosskip';

  @override
  String get appearance_emberbun => 'Emberbun';

  @override
  String get appearance_tideling => 'Tideling';

  @override
  String get appearance_my_hatchling => 'My hatchling';

  @override
  String get appearance_at_rest => 'At rest';

  @override
  String get appearance_working => 'Working';

  @override
  String get appearance_thinking => 'Thinking';

  @override
  String get appearance_waiting_for_you => 'Waiting for you';

  @override
  String get appearance_reply_ready => 'Reply ready';

  @override
  String get appearance_turn_failed => 'Turn failed';

  @override
  String get appearance_small => 'Small';

  @override
  String get appearance_medium => 'Medium';

  @override
  String get appearance_large => 'Large';

  @override
  String get appearance_hello => 'Hello!';

  @override
  String get appearance_unread_reply => 'Unread reply';

  @override
  String get appearance_compose => 'Compose';

  @override
  String get appearance_say_hello => 'Say hello';

  @override
  String get appearance_pet_image_failed =>
      'Could not open that image. Choose a smaller PNG or JPEG.';

  @override
  String get appearance_pet_companion => 'Pet companion';

  @override
  String get appearance_pet_companion_hint =>
      'Show a companion while you chat.';

  @override
  String get appearance_adopt_a_companion => 'Adopt a companion';

  @override
  String get appearance_roam_when_idle => 'Roam when idle';

  @override
  String get appearance_pet_size => 'Pet size';

  @override
  String get appearance_hatch_from_a_local_picture =>
      'Hatch from a local picture';

  @override
  String get appearance_pet_image_limits =>
      'Choose a PNG or JPEG (up to 4 MiB, 4096 px per side and 8 MP). Preview it first. Hatching saves one 24 × 24 pixel portrait and replaces your previous hatchling.';

  @override
  String get appearance_choose_picture => 'Choose picture';

  @override
  String get appearance_hatchling_preview => 'Hatchling preview';

  @override
  String get appearance_hatch_and_adopt => 'Hatch and adopt';

  @override
  String get appearance_discard_draft => 'Discard draft';

  @override
  String get appearance_forget_saved_hatchling => 'Forget saved hatchling';

  @override
  String get appearance_radio => 'Radio';

  @override
  String appearance_radio_hint(String stations) {
    return 'Streams come straight from $stations and start only when you press Play. Station search stays on this device.';
  }

  @override
  String get appearance_radio_save_failed =>
      'Radio settings could not be saved.';

  @override
  String get appearance_choose_a_station => 'Choose a station';

  @override
  String get appearance_pause_radio => 'Pause radio';

  @override
  String get appearance_play_radio => 'Play radio';

  @override
  String get appearance_next_station => 'Next station';

  @override
  String get appearance_radio_trace_semantics =>
      'Stream activity. Audio levels are unavailable, so this line stays flat.';

  @override
  String get appearance_radio_is_off => 'Radio is off';

  @override
  String get appearance_paused => 'Paused';

  @override
  String get appearance_connecting => 'Connecting…';

  @override
  String get appearance_live => 'Live';

  @override
  String get appearance_stream_unavailable => 'Stream unavailable';

  @override
  String appearance_now_playing(String credit) {
    return 'Now playing: $credit';
  }

  @override
  String get appearance_audio_only_waveform_unavailable =>
      'Audio only · waveform unavailable';

  @override
  String get appearance_volume => 'Volume';

  @override
  String get appearance_search_presets => 'Search presets';

  @override
  String get appearance_no_stations_found => 'No stations found';

  @override
  String appearance_unpin_station(String station) {
    return 'Unpin station: $station';
  }

  @override
  String appearance_pin_station(String station) {
    return 'Pin station: $station';
  }

  @override
  String get appearance_radio_picker_metadata_notice =>
      'While this picker is open, playing stations may share track details directly from the broadcaster.';

  @override
  String get appearance_message_from_your_companion =>
      'Message from your companion';

  @override
  String get appearance_send_to_the_open_chat => 'Send to the open chat';

  @override
  String get appearance_tour_theme_body =>
      'Import a VS Code colour theme from a file on this device, then choose which variant to keep.';

  @override
  String get appearance_tour_fonts_title => 'Reading fonts';

  @override
  String get appearance_tour_fonts_body =>
      'Chat prose and terminal code use separate faces shipped with Ares.';

  @override
  String get appearance_tour_direction_title => 'Transcript direction';

  @override
  String get appearance_tour_direction_body =>
      'Leave this on automatic, or force the transcript left to right or right to left.';

  @override
  String get appearance_tour_pet_title => 'Companion';

  @override
  String get appearance_tour_pet_body =>
      'The companion is off until you adopt one. Pop-out adds a small composer.';

  @override
  String get appearance_tour_radio_body =>
      'Radio stays off until you enable it. Play is what opens a stream.';

  @override
  String get appearance_tip_theme =>
      'Imported themes replace the built-in palette until you clear the selection. Only the colours are kept.';

  @override
  String get appearance_tip_pet =>
      'The companion stores one small portrait on this device. It does not upload the picture you hatch from.';

  @override
  String get appearance_theme_import_failed =>
      'Could not import that theme. Choose a VS Code colour theme saved as a .vsix, .json or .jsonc file.';

  @override
  String get render_widget_file_truncated =>
      'Only the start of this file was read, so the widget may be incomplete.';

  @override
  String get setup_beat_title => 'Setup';

  @override
  String setup_beat_use_name(String name) {
    return 'Use $name';
  }

  @override
  String get setup_beat_name_hint => 'What should Hermes call you?';

  @override
  String get setup_beat_on_computer =>
      'This step is done in Hermes on the computer it runs on. Continue keeps what is set up there.';

  @override
  String get setup_beat_not_waiting =>
      'This setup card is no longer waiting for an answer.';

  @override
  String get catalog_kind_plugin => 'Plugin';

  @override
  String get catalog_kind_skill => 'Skill';

  @override
  String get catalog_kind_mcp => 'MCP server';

  @override
  String get catalog_tier_official => 'Official';

  @override
  String get catalog_tier_verified => 'Verified';

  @override
  String get catalog_tier_community => 'Community';

  @override
  String get catalog_install => 'Install';

  @override
  String get catalog_waiting => 'Waiting for your choice';

  @override
  String get catalog_installed => 'Installed';

  @override
  String get catalog_installed_off => 'Installed, not turned on';

  @override
  String get catalog_skipped => 'Skipped';

  @override
  String get catalog_not_installed => 'Not installed';

  @override
  String catalog_target_profile(String profile) {
    return 'Installs into the $profile profile';
  }

  @override
  String catalog_source(String repo, String sha) {
    return '$repo at $sha';
  }

  @override
  String catalog_scan(String status, String summary) {
    return 'Security scan: $status. $summary';
  }

  @override
  String catalog_requires_hermes(String range) {
    return 'Needs Hermes $range';
  }

  @override
  String catalog_skill_ready(String name) {
    return 'Skill $name is ready to use';
  }

  @override
  String catalog_missing_env(String names) {
    return 'Still needs: $names';
  }

  @override
  String catalog_server_error(String name, String error) {
    return '$name did not connect: $error';
  }

  @override
  String get catalog_send_failed => 'Your choice was not sent. Try again.';

  @override
  String get attachment_video_speed => 'Playback speed';

  @override
  String get catalog_installing => 'Installing…';

  @override
  String get catalog_phase_downloading => 'Downloading…';

  @override
  String get catalog_phase_python_packages => 'Installing Python packages…';

  @override
  String get catalog_phase_loading_tools => 'Loading its tools…';

  @override
  String get setup_beat_send_failed => 'Your answer was not sent. Try again.';

  @override
  String catalog_tool_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tools',
      one: '1 tool',
    );
    return '$_temp0';
  }

  @override
  String get render_svg_not_drawn => 'This SVG was not drawn.';

  @override
  String get render_notes_directive => 'Notes directive';

  @override
  String get render_maths_source => 'Maths source';

  @override
  String get render_inline_maths_source => 'Inline maths source';

  @override
  String get render_sequence_outline => 'Sequence outline';

  @override
  String get render_diagram_outline => 'Diagram outline';

  @override
  String render_revision_of(int index, int count) {
    return 'Revision $index of $count';
  }

  @override
  String get render_previous_revision => 'Previous revision';

  @override
  String get render_next_revision => 'Next revision';

  @override
  String get render_show_rendered => 'Rendered';

  @override
  String get render_show_source => 'Source';

  @override
  String render_copied_file(String name) {
    return 'Copied $name';
  }

  @override
  String render_copy_file(String name) {
    return 'Copy $name';
  }

  @override
  String get render_artifact_too_long =>
      'This artefact is too long to show as a page here.';

  @override
  String get render_active_content_removed =>
      'Scripts, frames and external addresses were removed.';

  @override
  String render_widget_file(String file) {
    return 'Widget $file';
  }

  @override
  String get render_widget_runs_as_text =>
      'Runs as text in this chat. Scripts and external frames are removed.';

  @override
  String get render_load_widget => 'Load widget';

  @override
  String get render_widget_open_browser => 'Open in browser';

  @override
  String get render_widget_browser_failed => 'Could not open the browser.';

  @override
  String get render_not_html_widget => 'This file is not an HTML widget.';

  @override
  String get render_widget_sent => 'Sent to this chat';

  @override
  String get render_widget_not_sent => 'Not sent to this chat';

  @override
  String get render_widget_throttled => 'Wait a moment before sending again';

  @override
  String get render_widget_too_long => 'This request is too long to send';

  @override
  String get render_widget_no_gesture => 'Tap a control in the widget to send';

  @override
  String get render_widget_invalid => 'This request could not be sent';

  @override
  String get render_inspected_image => 'Inspected image';

  @override
  String get render_contributions => 'Contributions';

  @override
  String get render_contributions_intro =>
      'Only contributions compiled into Ares can add to a reply. Chat text cannot register one, and a grant applies to this connection only.';

  @override
  String render_grant_plugin(String name) {
    return 'Grant $name';
  }

  @override
  String render_revoke_plugin(String name) {
    return 'Revoke $name';
  }

  @override
  String render_plugin_slots(String directive) {
    return 'reply cards for ::$directive';
  }

  @override
  String get render_plugin_notes => 'Notes';

  @override
  String get catalog_scan_passed => 'passed';

  @override
  String get catalog_scan_warnings => 'found warnings';

  @override
  String get catalog_scan_failed => 'failed';

  @override
  String get deployment_token_label => 'Deployment token (optional)';

  @override
  String get deployment_token_helper =>
      'For Hermes Dashboard session tokens sent as X-Hermes-Session-Token. Not stored in plaintext preferences.';

  @override
  String get deployment_token_hint => 'Dashboard session token';

  @override
  String get custom_headers_label => 'Custom headers (optional)';

  @override
  String get custom_headers_helper =>
      'One per line, e.g. X-Custom: value. Forbidden headers are rejected.';

  @override
  String get custom_headers_hint => 'e.g. X-Custom-Header: value';

  @override
  String get desktop_tray_open => 'Open Ares';

  @override
  String get desktop_tray_new_chat => 'New chat';

  @override
  String get desktop_tray_quick_entry => 'Quick entry…';

  @override
  String get desktop_tray_pause_notifications => 'Pause notifications';

  @override
  String get desktop_tray_quit => 'Quit Ares';

  @override
  String get desktop_integration_title => 'Desktop integration';

  @override
  String get desktop_tray_setting => 'Show Ares in the tray or menu bar';

  @override
  String get desktop_tray_setting_help =>
      'Open Ares, start a chat, open quick entry, pause notifications or quit from the icon.';

  @override
  String get desktop_close_to_tray_setting =>
      'Keep running in the tray when the window closes';

  @override
  String get desktop_tray_unsupported =>
      'This desktop has no system tray Ares can use.';

  @override
  String get quick_entry_title => 'Quick entry';

  @override
  String get quick_entry_hint => 'Type a prompt for Ares…';

  @override
  String get quick_entry_submit => 'Put in composer';

  @override
  String get quick_entry_never_sends =>
      'Enter puts the text in the chat\'s composer. Nothing is sent until you press Send.';

  @override
  String get quick_entry_unavailable =>
      'Quick entry couldn\'t open. Try again.';

  @override
  String get desktop_hotkey_setting => 'Quick entry shortcut';

  @override
  String desktop_hotkey_help(String shortcut) {
    return 'Press $shortcut anywhere to open quick entry.';
  }

  @override
  String desktop_hotkey_conflict(String shortcut) {
    return 'Another app already uses $shortcut. Choose a different shortcut.';
  }

  @override
  String get desktop_hotkey_unsupported =>
      'This desktop does not let apps register a global shortcut (for example on Wayland).';

  @override
  String get desktop_hotkey_no_modifier => 'Include Cmd, Ctrl or Alt.';

  @override
  String get desktop_hotkey_super_key =>
      'The Windows or Super key is reserved for the system.';

  @override
  String get desktop_hotkey_reserved =>
      'The system already uses this shortcut.';

  @override
  String desktop_hotkey_in_app(String action) {
    return 'Ares already uses this shortcut for $action.';
  }

  @override
  String get desktop_hotkey_change => 'Change';

  @override
  String get desktop_hotkey_reset => 'Use default';

  @override
  String get capture_screen_action => 'Capture screen';

  @override
  String get capture_screen_help =>
      'Adds a screenshot to the message as a draft. Nothing is sent until you press Send.';

  @override
  String get capture_screen_unavailable =>
      'Screen capture isn\'t available on this desktop.';

  @override
  String get capture_screen_failed =>
      'Couldn\'t capture the screen. Try again.';

  @override
  String get capture_permission_title => 'Allow screen recording';

  @override
  String get capture_permission_body =>
      'To capture a window, Ares needs the Screen Recording permission. Turn on Ares in System Settings > Privacy & Security > Screen Recording, then try again.';

  @override
  String get capture_open_settings => 'Open System Settings';

  @override
  String get keep_awake_title => 'Keep computer awake';

  @override
  String get keep_awake_title_mobile => 'Keep screen on';

  @override
  String get keep_awake_mode_off => 'Off';

  @override
  String get keep_awake_mode_while_working => 'While working';

  @override
  String get keep_awake_mode_always => 'Always';

  @override
  String get keep_awake_off_help => 'Never block system sleep (default).';

  @override
  String get keep_awake_while_working_help =>
      'Prevent idle sleep only while an agent turn is running.';

  @override
  String get keep_awake_always_help =>
      'Prevent idle sleep while Ares is open on this device.';

  @override
  String get keep_awake_off_help_mobile =>
      'Let the screen turn off as usual (default).';

  @override
  String get keep_awake_while_working_help_mobile =>
      'Keep the screen on while an agent turn is running and Ares is open.';

  @override
  String get keep_awake_always_help_mobile =>
      'Keep the screen on while Ares is open.';

  @override
  String get ng_token_gateway_has_no_sign_in =>
      'This gateway has no sign-in, so it can\'t check a deployment token. Turn on dashboard authentication on the host (or update Hermes), then try again.';

  @override
  String get palette_open => 'App command palette';

  @override
  String get palette_no_matches => 'No matching actions';

  @override
  String get palette_filter_hint => 'Type to filter actions…';

  @override
  String get palette_keys_move => '↑↓ to move';

  @override
  String get palette_keys_run => 'Enter to run';

  @override
  String get palette_keys_close => 'Esc to close';

  @override
  String get palette_search_sessions => 'Search sessions';

  @override
  String get palette_scheduled_crons => 'Scheduled / Crons';

  @override
  String get palette_capabilities_skills => 'Capabilities & skills';

  @override
  String get palette_insights_usage => 'Insights & usage';

  @override
  String get palette_more_projects => 'More & projects';

  @override
  String get deeplink_chat_not_found =>
      'Chat not found in the list. It may not have loaded yet.';

  @override
  String get keyboard_shortcuts_title => 'Keyboard shortcuts';

  @override
  String get shortcuts_reset_all => 'Reset all';

  @override
  String get shortcuts_reset_to_default => 'Reset to default';

  @override
  String get composer_enter_newline_title => 'Enter adds a new line';

  @override
  String composer_enter_newline_subtitle(String shortcut) {
    return 'Send with $shortcut instead. Shift+Enter always adds a new line.';
  }

  @override
  String get shortcut_action_command_palette => 'Command palette';

  @override
  String get shortcut_action_new_chat => 'New chat';

  @override
  String get shortcut_action_search => 'Search';

  @override
  String get shortcut_action_settings => 'Settings';

  @override
  String shortcut_action_go_to_tab(int number) {
    return 'Go to tab $number';
  }

  @override
  String shortcuts_conflict(String first, String second, String chord) {
    return 'Conflict: \"$first\" and \"$second\" both use $chord. The custom shortcut keeps its default until you change one of them.';
  }

  @override
  String shortcuts_editor_title(String action) {
    return 'Shortcut: $action';
  }

  @override
  String get shortcuts_editor_help =>
      'Press a key combination, or choose modifiers and a key below:';

  @override
  String get shortcuts_editor_needs_modifier =>
      'Select at least Cmd/Meta, Ctrl or Alt so typing in the composer is unaffected.';

  @override
  String shortcuts_text_editing_warning(String chord) {
    return '$chord is a text editing shortcut (copy, paste, cut, undo, redo or select all). Binding it here takes it away from text fields.';
  }

  @override
  String shortcuts_text_editing_in_use(String action, String chord) {
    return '\"$action\" uses $chord, a text editing shortcut. Text fields lose it while it is bound here.';
  }

  @override
  String custom_headers_problem_format(int line) {
    return 'Line $line: expected \"Name: Value\"';
  }

  @override
  String custom_headers_problem_missing_name(int line) {
    return 'Line $line: missing header name';
  }

  @override
  String custom_headers_problem_invalid_name(int line, String name) {
    return 'Line $line: invalid header name \"$name\"';
  }

  @override
  String custom_headers_problem_reserved(int line, String name) {
    return 'Line $line: \"$name\" is reserved and cannot be passed through';
  }

  @override
  String custom_headers_problem_empty_value(int line) {
    return 'Line $line: empty header value';
  }

  @override
  String get ng_enter_a_deployment_token => 'Enter a deployment session token.';

  @override
  String get ng_custom_headers => 'Custom headers';

  @override
  String get ng_custom_headers_help =>
      'Extra HTTP headers for this gateway (Name: Value, one per line), sent on its REST and WebSocket calls. They are kept in the secure credential store. Authentication and hop-by-hop headers are rejected.';

  @override
  String get ng_use_a_deployment_token => 'Use a deployment session token';

  @override
  String get ng_sign_in_with_deployment_token =>
      'Sign in with deployment token';

  @override
  String get ng_signed_in_with_deployment_token =>
      'Signed in with the deployment token.';

  @override
  String get auto_speak_replies_title => 'Auto-read replies aloud';

  @override
  String get auto_speak_replies_subtitle =>
      'Reads each new reply aloud when a turn completes. Off by default; the per-chat spoken-replies toggle still applies.';

  @override
  String get ng_auto_read_replies_title => 'Auto-read replies';

  @override
  String get ng_auto_read_replies_subtitle =>
      'Reads each new reply aloud when a turn completes. Off by default.';

  @override
  String get barge_in_title => 'Barge in';

  @override
  String get barge_in_subtitle =>
      'Speak over a reply to cut it short. The microphone stays on while replies are read aloud.';

  @override
  String get barge_in_mic_live => 'Microphone on: speak to cut the reply short';

  @override
  String get ng_barge_in_title => 'Barge in';

  @override
  String get ng_barge_in_subtitle =>
      'Speak over a reply to cut it short. The microphone stays on while replies are read aloud.';

  @override
  String get ng_barge_in_mic_live =>
      'Microphone on: speak to cut the reply short';

  @override
  String get wake_word_title => 'Wake word';

  @override
  String get wake_word_subtitle =>
      'Hands-free wake detection on the gateway. Off by default; streams microphone audio only when client capture is active.';

  @override
  String wake_word_listening(String phrase) {
    return 'Listening for wake word \"$phrase\"';
  }

  @override
  String wake_word_paused(String phrase) {
    return 'Wake word \"$phrase\" — paused';
  }

  @override
  String wake_word_off(String phrase) {
    return 'Wake word \"$phrase\" — off';
  }

  @override
  String get wake_word_arming => 'Arming wake word…';

  @override
  String get wake_word_stop => 'Stop wake word';

  @override
  String get wake_word_rearm => 'Re-arm';

  @override
  String get wake_word_capture_mode => 'Capture mode';

  @override
  String get wake_word_capture_auto => 'Automatic';

  @override
  String get wake_word_capture_client => 'This device\'s microphone';

  @override
  String get wake_word_capture_local => 'Gateway host microphone';

  @override
  String get wake_word_capture_unavailable =>
      'This gateway doesn\'t let apps change the capture mode. Set wake_word.capture in the Hermes config on the gateway host.';

  @override
  String get wake_word_input_device => 'Input microphone';

  @override
  String get wake_word_default_device => 'System default';

  @override
  String get ng_wake_word_title => 'Wake word';

  @override
  String get ng_wake_word_subtitle =>
      'Hands-free wake detection on the gateway. Off by default.';

  @override
  String get voice_engine_title => 'Voice conversation engine';

  @override
  String get voice_engine_subtitle =>
      'Choose how hands-free voice conversations run on this gateway profile.';

  @override
  String get voice_engine_chained =>
      'Chained (speech-to-text → Hermes → speech)';

  @override
  String get voice_engine_chained_short => 'Chained';

  @override
  String get voice_engine_live => 'GPT-Live (real-time voice)';

  @override
  String get voice_engine_live_short => 'GPT-Live';

  @override
  String get voice_engine_live_needs_key =>
      'Configure an OpenAI API key on the gateway host to enable GPT-Live.';

  @override
  String voice_engine_fallback_chained(String reason) {
    return 'GPT-Live unavailable ($reason) — using Chained voice.';
  }

  @override
  String get voice_live_start => 'Start voice conversation';

  @override
  String get voice_live_stop => 'End voice conversation';

  @override
  String get voice_live_mute => 'Mute microphone';

  @override
  String get voice_live_unmute => 'Unmute microphone';

  @override
  String get voice_live_interrupt => 'Interrupt or respond now';

  @override
  String get voice_live_listening => 'Listening';

  @override
  String get voice_live_speaking => 'Speaking';

  @override
  String get voice_live_thinking => 'Thinking';

  @override
  String get voice_live_muted => 'Muted';

  @override
  String get voice_live_ended_connection_lost =>
      'The live voice session lost its connection.';

  @override
  String get voice_live_ended_closed =>
      'The live voice session was closed by the service.';

  @override
  String wake_word_other_profile(String profile) {
    return 'That wake word belongs to profile \"$profile\". Open a connection to that profile to answer it.';
  }

  @override
  String get wake_word_reason_disabled => 'Off — tap to enable';

  @override
  String get wake_word_reason_surface =>
      'Scoped to another surface (config wake_word.surface)';

  @override
  String get wake_word_reason_owned =>
      'Another surface owns the wake-word listener';

  @override
  String wake_word_reason_owned_by(String surface) {
    return 'Another surface ($surface) owns the wake-word listener';
  }

  @override
  String get wake_word_reason_unavailable =>
      'Wake word unavailable on this gateway';

  @override
  String get wake_word_reason_permission_denied =>
      'Microphone permission denied';

  @override
  String get wake_word_reason_permission_required =>
      'Microphone permission required — tap to enable';

  @override
  String get voice_live_not_enabled =>
      'GPT-Live is not enabled for this profile.';

  @override
  String get voice_live_not_available => 'GPT-Live is not available';

  @override
  String voice_live_start_failed(String error) {
    return 'GPT-Live could not start: $error';
  }

  @override
  String voice_direct_stt_timeout(String seconds, String provider) {
    return 'Transcription timed out after ${seconds}s ($provider did not answer)';
  }

  @override
  String voice_direct_stt_error(String provider, String status) {
    return '$provider STT error (HTTP $status)';
  }

  @override
  String voice_direct_tts_failed(String provider) {
    return '$provider TTS request failed';
  }

  @override
  String voice_direct_tts_error(String provider, String status) {
    return '$provider TTS error (HTTP $status)';
  }

  @override
  String ng_voice_tts_timeout(String provider, String seconds) {
    return '$provider did not answer within ${seconds}s, so read aloud stopped';
  }

  @override
  String ng_voice_tts_unreachable(String provider) {
    return 'Could not reach $provider for read aloud. Check this device\'s connection.';
  }

  @override
  String ng_voice_tts_key_rejected(String provider, String status) {
    return '$provider rejected the voice API key (HTTP $status). Check the key on your Hermes server.';
  }

  @override
  String ng_voice_tts_rate_limited(String provider) {
    return '$provider is limiting voice requests (HTTP 429). Try again in a moment.';
  }

  @override
  String get ng_voice_stream_segments_title => 'Start speaking sooner';

  @override
  String get ng_voice_stream_segments_subtitle =>
      'Read long replies in segments, so playback starts while the rest is still being prepared';

  @override
  String get ng_voice_highlight_title => 'Highlight the sentence being read';

  @override
  String get ng_voice_highlight_subtitle =>
      'While a long reply is read aloud, show the part being read under it';

  @override
  String ng_voice_segment_progress(String current, String total) {
    return 'Part $current of $total';
  }

  @override
  String ng_wake_status_listening(String phrase) {
    return 'Listening (\"$phrase\")';
  }

  @override
  String ng_wake_status_off(String phrase) {
    return 'Off (\"$phrase\")';
  }

  @override
  String ng_wire_setting_unavailable(Object setting) {
    return 'Changing $setting is not available on the shared gateway yet';
  }

  @override
  String ng_wire_method_unavailable(Object method) {
    return '$method is not available on the shared gateway yet';
  }

  @override
  String ng_wire_session_options_unsupported(Object options) {
    return 'Canonical gateway does not support explicit session options: $options';
  }

  @override
  String get ng_wire_prompt_stale =>
      'Prompt is stale or unavailable; reconnect before responding';

  @override
  String get ng_wire_revision_unavailable =>
      'Session revision unavailable; reopen the session before editing metadata';

  @override
  String get ng_wire_generation_unavailable =>
      'Session execution identity unavailable; reconnect before this command';

  @override
  String get ng_wire_message_not_saved =>
      'This message is not saved yet; wait for it to settle, then branch from it again';

  @override
  String get ng_wire_not_available => 'Not available on the shared gateway yet';

  @override
  String get edit_turn_title => 'Edit this prompt?';

  @override
  String get edit_turn_body =>
      'The prompt will be re-run from here. Later turns are archived.';

  @override
  String get edit_turn_send => 'Send';

  @override
  String get restore_turn_title => 'Restore to this checkpoint?';

  @override
  String get restore_turn_body =>
      'Everything after this prompt is removed from the conversation, and the prompt runs again from here.';

  @override
  String get restore_turn_confirm => 'Restore & rerun';

  @override
  String get edit_turn_later_turns_body =>
      'This will archive later turns from the conversation. Continue?';

  @override
  String get session_history => 'Session history';

  @override
  String get import_claude_or_codex => 'Import Claude or Codex';

  @override
  String get ng_session_history => 'Session history';

  @override
  String get ng_import_claude_or_codex => 'Import Claude or Codex';

  @override
  String get ng_edit_and_resend => 'Edit and resend';

  @override
  String get ng_restore_turn_confirm => 'Restore & rerun';

  @override
  String get rewind_target_unsaved =>
      'This message is not saved yet. Wait for it to settle, then edit it again.';

  @override
  String get rewind_turn_busy =>
      'The current reply has not stopped yet, so nothing was sent. Try again in a moment.';

  @override
  String get rewind_session_changed =>
      'This chat changed since it was opened here, so nothing was removed or sent. Reopen it, then try again.';

  @override
  String get history_lineage => 'Related chats';

  @override
  String get history_lineage_none =>
      'This chat has no forks or sibling branches.';

  @override
  String get history_lineage_unavailable =>
      'Related chats could not be read from this gateway.';

  @override
  String get history_lineage_parent => 'Parent';

  @override
  String get history_lineage_sibling => 'Sibling';

  @override
  String get history_lineage_fork => 'Fork';

  @override
  String get history_messages => 'Messages';

  @override
  String get history_messages_hint =>
      'Select a saved message to branch or rewind there.';

  @override
  String get history_messages_none => 'No saved messages yet.';

  @override
  String get history_messages_unavailable =>
      'The saved messages could not be read. Open this chat, then refresh.';

  @override
  String get history_role_user => 'You';

  @override
  String get history_role_assistant => 'Hermes';

  @override
  String get history_branch_here => 'Branch from here';

  @override
  String get history_rewind_here => 'Rewind to here';

  @override
  String get history_branch_title => 'Branch from this message';

  @override
  String get history_branch_body =>
      'This creates a new chat containing history through the selected message. The current chat stays as it is.';

  @override
  String get history_rewind_title => 'Rewind to this message';

  @override
  String get history_rewind_body =>
      'Messages from the selected one onward are removed from this chat. Files on the computer are not changed. Restoring those is a separate checkpoint action.';

  @override
  String history_branched(String id) {
    return 'Branched as $id';
  }

  @override
  String get history_open_chat => 'Open chat';

  @override
  String get history_mutate_unsupported =>
      'Branch and rewind need Hermes 0.23 or newer on this gateway.';

  @override
  String get history_checkpoints => 'Checkpoints';

  @override
  String get history_checkpoints_none =>
      'This session has no filesystem checkpoints.';

  @override
  String get history_checkpoints_unavailable =>
      'Checkpoints are not available on this gateway.';

  @override
  String get history_diff_none => 'No differences.';

  @override
  String get history_diff_loading => 'Loading the changes…';

  @override
  String get history_diff_failed =>
      'The changes could not be loaded, so this checkpoint cannot be restored yet.';

  @override
  String get history_restore_checkpoint => 'Restore checkpoint';

  @override
  String get history_restore_title => 'Restore this checkpoint';

  @override
  String get history_restore_body =>
      'The files the agent changed since this checkpoint go back to how they were then. Changes you made yourself are kept. Later chat messages can be removed as well. The conversation is not branched.';

  @override
  String get history_restore_body_all =>
      'Every file in the session folder goes back to this checkpoint, including changes you made yourself. Later chat messages can be removed as well. The conversation is not branched.';

  @override
  String get history_restore_own_edits => 'Also revert my own edits';

  @override
  String get history_restored => 'Checkpoint restored.';

  @override
  String history_restored_removed(int count) {
    return 'Checkpoint restored. $count chat messages were removed.';
  }

  @override
  String get history_export => 'Export';

  @override
  String get history_export_redact => 'Redact tokens';

  @override
  String get history_export_action => 'Export transcript';

  @override
  String get history_export_saved => 'Transcript saved.';

  @override
  String get history_export_unsupported =>
      'Export needs Hermes 0.23 or newer on this gateway.';

  @override
  String get history_import_unsupported =>
      'Claude and Codex import is not supported by this gateway.';

  @override
  String history_import_destination(String profile) {
    return 'Destination profile: $profile.';
  }

  @override
  String history_import_reading(String host, String profile, int count) {
    return 'Reading from $host · Destination profile: $profile. $count logs could not be read.';
  }

  @override
  String get history_import_all => 'All';

  @override
  String history_import_scan_failed(String reason) {
    return 'Could not scan host sessions: $reason';
  }

  @override
  String get history_import_none =>
      'No Claude Code or Codex sessions found on this host.';

  @override
  String get history_import_no_match => 'No matching host sessions.';

  @override
  String history_import_preview_failed(String reason) {
    return 'Could not preview session: $reason';
  }

  @override
  String get history_import_open => 'Open imported session';

  @override
  String get history_import_action => 'Import selected session';

  @override
  String get history_import_title => 'Import this session';

  @override
  String history_import_body(String profile) {
    return 'Copy this Claude or Codex session into profile \"$profile\" on this gateway.';
  }

  @override
  String history_import_body_existing(String profile) {
    return 'This session was already imported into \"$profile\". Continue with the existing copy.';
  }

  @override
  String history_imported(String id) {
    return 'Imported as $id';
  }

  @override
  String history_imported_already(String id) {
    return 'Already imported as $id';
  }

  @override
  String history_import_directory(String path) {
    return 'Directory: $path';
  }

  @override
  String history_import_preview_partial(int shown, int total) {
    return 'Preview shows $shown of $total.';
  }

  @override
  String history_failed(String reason) {
    return 'Could not finish: $reason';
  }

  @override
  String get history_error_unavailable =>
      'The gateway could not do this right now. Try again.';

  @override
  String get history_error_unsupported => 'This gateway does not support this.';

  @override
  String get history_error_denied => 'This gateway refused the request.';

  @override
  String get history_error_changed =>
      'This chat changed while this page was open. Refresh, then try again.';

  @override
  String get history_error_unbound =>
      'This chat is not open on the gateway. Open it, then try again.';

  @override
  String get history_error_invalid =>
      'The gateway sent an answer this app could not read.';

  @override
  String ng_dock_kanban(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kanban cards',
      one: '1 Kanban card',
    );
    return '$_temp0';
  }

  @override
  String ng_dock_kanban_done(int count) {
    return '$count done';
  }

  @override
  String get ng_show_kanban => 'Show Kanban cards';

  @override
  String get ng_hide_kanban => 'Hide Kanban cards';

  @override
  String get ng_kanban_status_triage => 'Triage';

  @override
  String get ng_kanban_status_todo => 'To do';

  @override
  String get ng_kanban_status_scheduled => 'Scheduled';

  @override
  String get ng_kanban_status_ready => 'Ready';

  @override
  String get ng_kanban_status_running => 'Running';

  @override
  String get ng_kanban_status_blocked => 'Blocked';

  @override
  String get ng_kanban_status_review => 'In review';

  @override
  String get ng_kanban_status_done => 'Done';

  @override
  String get ng_kanban_status_archived => 'Archived';

  @override
  String ng_kanban_open_card(String title) {
    return 'Open $title in Kanban';
  }

  @override
  String ng_kanban_show_all(int count) {
    return 'Show all $count';
  }

  @override
  String ng_kanban_this_chat(int count) {
    return 'This chat ($count)';
  }

  @override
  String get ng_kanban_close => 'Close Kanban';

  @override
  String get ng_kanban_block_no_dashboard =>
      'This connection has no dashboard access, so card status is not live and the board cannot open.';

  @override
  String get ng_kanban_block_unsupported =>
      'Kanban is not turned on for this gateway. Enable its kanban plugin to see live status and open the board.';

  @override
  String get ng_kanban_block_denied =>
      'Sign in to the dashboard to see live card status and open the board.';

  @override
  String get ng_kanban_block_insecure =>
      'Kanban needs HTTPS or a local connection, so card status is not live and the board cannot open.';

  @override
  String get ng_kanban_block_unreachable =>
      'Could not reach Kanban on this gateway. Card status may be out of date.';

  @override
  String get ng_kanban_block_stale =>
      'The connection changed. Reopen this chat to see live card status.';

  @override
  String get ng_cards_kanban_notice_dismiss => 'Hide this notice for this chat';

  @override
  String get ng_cards_kanban_notice_setting_title =>
      'Warn when Kanban is unavailable';

  @override
  String get ng_cards_kanban_notice_setting_subtitle =>
      'Show a line in chats explaining why Kanban card status is not live.';

  @override
  String get ng_sidebar_attention_first_title =>
      'Show chats that need you first';

  @override
  String get ng_sidebar_attention_first_subtitle =>
      'In the sidebar, list chats waiting for an approval or an answer first and say what each one needs.';

  @override
  String get ng_bots_tab_roster => 'Roster';

  @override
  String get ng_bots_tab_rooms => 'Rooms';

  @override
  String get ng_bots_tab_screen => 'Screen';

  @override
  String get ng_bots_tab_routines => 'Routines';

  @override
  String ng_bots_rooms_load_failed(String error) {
    return 'Could not load rooms: $error';
  }

  @override
  String ng_bots_routines_load_failed(String error) {
    return 'Could not load routines: $error';
  }

  @override
  String ng_bots_desktop_failed(String error) {
    return 'Bot Desktop: $error';
  }

  @override
  String get ng_bots_install_not_started =>
      'The gateway did not start the install.';

  @override
  String ng_bots_install_failed_error(String error) {
    return 'Install failed: $error';
  }

  @override
  String get ng_bots_install_cancelled => 'The install was cancelled.';

  @override
  String get ng_bots_install_no_sudo =>
      'sudo is not available on the gateway host. Run the command above there, then refresh.';

  @override
  String ng_bots_install_exit_code(String code) {
    return 'The install failed (exit code $code).';
  }

  @override
  String ng_bots_install_done(String bot) {
    return 'Bot Desktop installed for $bot';
  }

  @override
  String get ng_bots_start_failed => 'Start failed';

  @override
  String ng_bots_stop_title(String bot) {
    return 'Stop Bot Desktop for $bot?';
  }

  @override
  String get ng_bots_stop_human_held =>
      'Someone is controlling this screen. Stopping it ends their session and closes everything open on it.';

  @override
  String get ng_bots_stop_body =>
      'Everything open on the bot’s screen is closed.';

  @override
  String get ng_bots_stop_refused => 'Stop refused';

  @override
  String get ng_bots_take_over_reason => 'Take over from Ares';

  @override
  String ng_bots_take_over_failed(String error) {
    return 'Take over failed: $error';
  }

  @override
  String ng_bots_force_hand_back_title(String bot) {
    return 'Give $bot’s screen back to the bot?';
  }

  @override
  String get ng_bots_force_hand_back_body =>
      'A person is holding this screen. If they are still using it, they lose control.';

  @override
  String get ng_bots_hand_back => 'Hand back';

  @override
  String get ng_bots_hand_back_failed => 'Hand back failed';

  @override
  String get ng_bots_adopt_title => 'Adopt the new sandbox image?';

  @override
  String ng_bots_adopt_body(String bot, String current, String target) {
    return '$bot moves from $current to $target. Its container is recreated on the next terminal call; anything kept only in the current container is lost.';
  }

  @override
  String get ng_bots_adopt_image => 'Adopt image';

  @override
  String get ng_bots_image_switch_failed => 'Image switch failed';

  @override
  String get ng_bots_keep_refused => 'Keep refused';

  @override
  String ng_bots_chat_open_failed(String error) {
    return 'Could not open Bot Chat: $error';
  }

  @override
  String ng_bots_title(String connection) {
    return 'Bots · $connection';
  }

  @override
  String get ng_bots_protocol_tooltip =>
      'Gateway injects the teammate-messaging protocol itself — no extra SOUL.md protocol is sent.';

  @override
  String ng_bots_unavailable(String reason) {
    return 'Bots unavailable ($reason)';
  }

  @override
  String get ng_bots_account_changed =>
      'The account changed. Reconnect or refresh.';

  @override
  String get ng_bots_try_refresh =>
      'Try refreshing. If it persists, the gateway may not support bots.';

  @override
  String get ng_bots_search => 'Search bots';

  @override
  String get ng_bots_none_found => 'No bots found.';

  @override
  String get ng_bots_no_model => 'no model';

  @override
  String ng_bots_skill_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count skills',
      one: '1 skill',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_bot_chat => 'Bot Chat';

  @override
  String ng_bots_install_id(String id, String protocol) {
    return 'Gateway reports install id $id · bot_mode_protocol: $protocol';
  }

  @override
  String get ng_bots_protocol_note =>
      'The gateway injects the teammate-messaging protocol when bot_mode_protocol is set. Handle: default→hermes, otherwise the profile name.';

  @override
  String get ng_bots_no_rooms => 'No rooms yet. Create one from your roster.';

  @override
  String ng_bots_member_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_room_disbanded => 'disbanded';

  @override
  String get ng_bots_room_adopted => 'adopted';

  @override
  String get ng_bots_rooms_gateway => 'Gateway rooms';

  @override
  String get ng_bots_rooms_desktop => 'Desktop-driven rooms';

  @override
  String ng_bots_rooms_gateway_body(String methods) {
    return 'Rooms are owned by the gateway. Methods: $methods.';
  }

  @override
  String get ng_bots_rooms_no_seat =>
      'Rooms may not be seated by this gateway (persistent process required).';

  @override
  String get ng_bots_rooms_fallback =>
      'Classic fallback: the Desktop drives the group rounds (not newly created here).';

  @override
  String get ng_bots_create_room => 'Create room';

  @override
  String get ng_bots_refresh_rooms => 'Refresh rooms';

  @override
  String get ng_bots_room_created => 'Room created';

  @override
  String ng_bots_room_refused(String reason) {
    return 'Room creation refused ($reason)';
  }

  @override
  String ng_bots_room_failed(String error) {
    return 'Room creation failed: $error';
  }

  @override
  String get ng_bots_bot => 'Bot';

  @override
  String get ng_bots_screen_unavailable => 'Screen status unavailable';

  @override
  String get ng_bots_screen_unavailable_body =>
      'Start the bot’s screen to watch its thumbnail, or take over to use it yourself.';

  @override
  String get ng_bots_take_over_note =>
      'Take over opens the live screen and gives you control of it. Control goes back to the bot when you close the live screen, leave this page or put the app in the background.';

  @override
  String get ng_bots_not_installed => 'Not installed';

  @override
  String get ng_bots_unsupported_host => 'Unsupported host';

  @override
  String ng_bots_pid(String pid) {
    return 'pid $pid';
  }

  @override
  String ng_bots_missing(String items) {
    return 'missing: $items';
  }

  @override
  String ng_bots_blocked(String reason) {
    return 'blocked: $reason';
  }

  @override
  String get ng_bots_no_switch => 'No sandbox image switch is pending.';

  @override
  String ng_bots_switch_image(String current, String target) {
    return 'switch image: $current → $target';
  }

  @override
  String get ng_bots_bot_in_control => 'the bot is in control';

  @override
  String get ng_bots_person_in_control => 'a person is in control';

  @override
  String get ng_bots_installing =>
      'Installing Bot Desktop on the gateway host…';

  @override
  String get ng_bots_install_unfinished => 'The install did not finish';

  @override
  String get ng_bots_install => 'Install';

  @override
  String get ng_bots_start => 'Start';

  @override
  String get ng_bots_take_over => 'Take over';

  @override
  String get ng_bots_keep_image => 'Keep current image';

  @override
  String ng_bots_missing_pieces(String items) {
    return 'The gateway reported missing pieces: $items';
  }

  @override
  String get ng_bots_install_missing => 'Install missing pieces';

  @override
  String get ng_bots_thumbnail_unavailable => 'Thumbnail unavailable';

  @override
  String get ng_bots_thumbnail_title => 'Screen thumbnail (live)';

  @override
  String get ng_bots_thumbnail_suppressed =>
      'Thumbnail suppressed while the screen is human-held.';

  @override
  String get ng_bots_thumbnail_pending => 'Thumbnail not available yet.';

  @override
  String ng_bots_routines_of(String bot) {
    return '$bot · routines';
  }

  @override
  String get ng_bots_add_routine => 'Add routine';

  @override
  String get ng_bots_no_routines => 'No routines for this bot.';

  @override
  String get ng_bots_routines_note =>
      'Routines are [bot:<name>]-tagged jobs owned by the bot’s profile store. Legacy delegated routines are force-paused on load.';

  @override
  String ng_bots_routine_last(String status) {
    return 'last: $status';
  }

  @override
  String ng_bots_routine_next(String time) {
    return 'next: $time';
  }

  @override
  String ng_bots_routine_error(String error) {
    return 'error: $error';
  }

  @override
  String ng_bots_remove_routine_title(String routine) {
    return 'Remove routine $routine?';
  }

  @override
  String ng_bots_remove_routine_body(String bot) {
    return 'The routine is deleted from $bot’s schedule. This cannot be undone.';
  }

  @override
  String ng_bots_routine_action_failed(String action, String error) {
    return '$action failed: $error';
  }

  @override
  String get ng_bots_not_connected => 'Not connected.';

  @override
  String ng_bots_add_failed(String error) {
    return 'Add failed: $error';
  }

  @override
  String get ng_bots_routine_added => 'Routine added';

  @override
  String get ng_bots_routine_enabled => 'enabled';

  @override
  String get ng_bots_routine_paused => 'paused';

  @override
  String ng_bots_path(String path) {
    return 'Path: $path';
  }

  @override
  String get ng_bots_chat_present => 'Bot Chat present';

  @override
  String get ng_bots_chat_missing => 'Bot Chat missing';

  @override
  String ng_bots_last_session(String preview) {
    return 'Last session: $preview';
  }

  @override
  String get ng_bots_open_chat => 'Open Bot Chat';

  @override
  String get ng_bots_desktop => 'Bot Desktop';

  @override
  String get ng_bots_room_name => 'Room name';

  @override
  String get ng_bots_select_member => 'Select at least one member.';

  @override
  String get ng_bots_sudo_title => 'Administrator password';

  @override
  String ng_bots_sudo_body(String bot) {
    return 'Installing Bot Desktop for $bot needs sudo on the gateway host. The password is sent only to that gateway, for this install, and is not saved.';
  }

  @override
  String get ng_bots_sudo_password => 'sudo password';

  @override
  String get ng_bots_new_routine => 'New routine';

  @override
  String get ng_bots_routine_title => 'Title';

  @override
  String get ng_bots_routine_instruction => 'Instruction';

  @override
  String get ng_bots_cron => 'Cron expression';

  @override
  String get ng_bots_interval => 'Interval';

  @override
  String get ng_bots_cron_help => '0 9 * * * runs every day at 09:00';

  @override
  String get ng_bots_every => 'Every';

  @override
  String get ng_bots_unit_minutes => 'minutes';

  @override
  String get ng_bots_unit_hours => 'hours';

  @override
  String get ng_bots_unit_days => 'days';

  @override
  String get ng_bots_stop_after => 'Stop after (runs)';

  @override
  String get ng_bots_stop_after_help => 'Leave blank to keep running';

  @override
  String get ng_bots_send_results => 'Send results to';

  @override
  String get ng_bots_run_history => 'Run history only';

  @override
  String get ng_bots_continuity => 'Continue from the previous run';

  @override
  String get ng_bots_account_changed_refresh =>
      'Account changed. Refresh before continuing.';

  @override
  String ng_bots_room_load_failed(String error) {
    return 'Could not load room: $error';
  }

  @override
  String ng_bots_send_failed(String error) {
    return 'Send failed: $error';
  }

  @override
  String ng_bots_stop_failed(String error) {
    return 'Stop failed: $error';
  }

  @override
  String get ng_bots_stop_room => 'Stop room';

  @override
  String get ng_bots_send_message => 'Send a message';

  @override
  String get ng_bots_room_hint =>
      'Message the room (mention members with @handle)';

  @override
  String get ng_bots_history => 'History';

  @override
  String ng_bots_revision(String revision) {
    return 'revision $revision';
  }

  @override
  String ng_bots_last_error(String error) {
    return 'last error: $error';
  }

  @override
  String get ng_bots_members => 'Members';

  @override
  String get ng_bots_room_context => 'Room context';

  @override
  String ng_bots_purpose(String purpose) {
    return 'Purpose: $purpose';
  }

  @override
  String ng_bots_notes(String notes) {
    return 'Notes: $notes';
  }

  @override
  String ng_bots_routing(String routing) {
    return 'Routing: $routing';
  }

  @override
  String ng_bots_lead(String member) {
    return 'lead $member';
  }

  @override
  String get ng_bots_viewer_you_control =>
      'You control this screen. The bot waits until you hand it back.';

  @override
  String get ng_bots_viewer_handed_back => 'Control is back with the bot.';

  @override
  String get ng_bots_viewer_background =>
      'Control went back to the bot because the app left the foreground.';

  @override
  String get ng_bots_viewer_taken =>
      'Someone else took control of this screen.';

  @override
  String get ng_bots_viewer_lost =>
      'The live view was lost, so control went back to the bot.';

  @override
  String ng_bots_viewer_title(String bot) {
    return 'Bot Desktop · $bot';
  }

  @override
  String get ng_bots_viewer_type_hint => 'Type on the bot’s screen';

  @override
  String get ng_bots_viewer_type => 'Type it';

  @override
  String get ng_bots_viewer_enter => 'Enter';

  @override
  String get ng_bots_viewer_backspace => 'Backspace';

  @override
  String get ng_more_kanban => 'Kanban';

  @override
  String get ng_more_kanban_subtitle =>
      'Boards, task dependencies, worker assignment and logs';

  @override
  String get ng_agents => 'Agents';

  @override
  String ng_agents_title(String connection) {
    return 'Agents · $connection';
  }

  @override
  String get ng_pantheon_change => 'Change avatar';

  @override
  String get ng_pantheon_tone_theme => 'Your theme';

  @override
  String get ng_pantheon_tone_mono => 'Mono';

  @override
  String get ng_pantheon_suggested => 'Suggested';

  @override
  String get ng_pantheon_publish => 'Also save as a picture for other apps';

  @override
  String get ng_pantheon_saved_local =>
      'Saved on this device only. This gateway cannot store avatars.';

  @override
  String get ng_pantheon_save_failed => 'Couldn\'t save the avatar.';

  @override
  String ng_agents_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count agents',
      one: '1 agent',
    );
    return '$_temp0';
  }

  @override
  String get ng_agents_pick => 'Choose an agent to open its chat.';

  @override
  String get ng_agents_details => 'Agent details';

  @override
  String get ng_more_bots => 'Bots';

  @override
  String get ng_more_bots_subtitle => 'Roster, rooms, routines and Bot Desktop';

  @override
  String get ng_slash_kanban => 'Open the Kanban board';

  @override
  String get ng_slash_bots => 'Open your bots';

  @override
  String ng_board_card_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String ng_board_event_toast(String task, String event) {
    return 'Kanban $task: $event';
  }

  @override
  String get ng_board_task => 'task';

  @override
  String ng_board_refused_http(String status) {
    return 'Action refused (HTTP $status).';
  }

  @override
  String get ng_board_err_unsupported =>
      'Kanban plugin is not enabled on this gateway.';

  @override
  String get ng_board_err_denied =>
      'Sign-in or permission required on this gateway.';

  @override
  String get ng_board_err_stale =>
      'Gateway owner changed. Refresh before continuing.';

  @override
  String get ng_board_err_insecure =>
      'HTTPS (or loopback) is required for Kanban workspace operations.';

  @override
  String get ng_board_err_unreachable =>
      'Could not reach the Kanban service on this gateway.';

  @override
  String get ng_board_err_failed => 'Operation failed. Refresh and try again.';

  @override
  String ng_board_block_title(String task) {
    return 'Block $task';
  }

  @override
  String get ng_board_block_reason => 'Blocker reason';

  @override
  String get ng_board_block_hint => 'What is blocking this card?';

  @override
  String ng_board_review_title(String task) {
    return 'Request review for $task';
  }

  @override
  String get ng_board_review_summary => 'Review summary';

  @override
  String get ng_board_review_hint => 'What was implemented and verified?';

  @override
  String ng_board_move_title(String cards, String column) {
    return 'Move $cards to $column?';
  }

  @override
  String ng_board_move_body(String board) {
    return 'Every selected card on $board changes column. A card that is running stops running.';
  }

  @override
  String get ng_board_move => 'Move';

  @override
  String ng_board_moved(String column) {
    return 'Moved cards to $column';
  }

  @override
  String ng_board_unassign_title(String cards) {
    return 'Unassign $cards?';
  }

  @override
  String ng_board_assign_title(String cards, String profile) {
    return 'Assign $cards to @$profile?';
  }

  @override
  String get ng_board_assign_body =>
      'Cards that are running are reclaimed first: their workers are stopped.';

  @override
  String get ng_board_unassign => 'Unassign';

  @override
  String get ng_board_assign => 'Assign';

  @override
  String get ng_board_unassigned_done => 'Unassigned selected cards';

  @override
  String ng_board_assigned_done(String profile) {
    return 'Assigned @$profile';
  }

  @override
  String ng_board_archive_title(String cards) {
    return 'Archive $cards?';
  }

  @override
  String ng_board_archive_body(String board) {
    return 'Archived cards leave $board. Turn on Archived to see them again.';
  }

  @override
  String get ng_board_archived_done => 'Archived selected cards';

  @override
  String ng_board_delete_title(String cards) {
    return 'Delete $cards?';
  }

  @override
  String ng_board_delete_body(String board) {
    return 'This permanently deletes the selected cards from $board.';
  }

  @override
  String ng_board_deleted(String cards) {
    return 'Deleted $cards.';
  }

  @override
  String ng_board_partial_failure(String failed, String total, String reason) {
    return '$failed of $total failed: $reason';
  }

  @override
  String get ng_board_refused => 'refused';

  @override
  String ng_board_dispatched(
    String spawned,
    String promoted,
    String reclaimed,
  ) {
    return 'Dispatched: $spawned spawned, $promoted promoted, $reclaimed reclaimed.';
  }

  @override
  String ng_board_board_archived(String board) {
    return 'Archived board $board';
  }

  @override
  String ng_board_board_archived_to(String path) {
    return 'Archived to $path';
  }

  @override
  String ng_board_exported(String board, String archive) {
    return 'Exported $board to $archive';
  }

  @override
  String ng_board_imported(String board, String warnings) {
    return 'Imported board $board$warnings';
  }

  @override
  String ng_board_created(String task) {
    return 'Created $task';
  }

  @override
  String get ng_board_orchestration_saved => 'Saved Kanban orchestration';

  @override
  String get ng_board_auto_describe_unavailable => 'Auto-describe unavailable';

  @override
  String ng_board_description_updated(String profile) {
    return 'Updated @$profile description';
  }

  @override
  String ng_board_title(String board) {
    return 'Kanban · $board';
  }

  @override
  String ng_board_active(String count) {
    return '$count active';
  }

  @override
  String get ng_board_dispatch => 'Dispatch ready tasks now';

  @override
  String get ng_board_orchestration => 'Orchestration & workers';

  @override
  String get ng_board_new_task => 'New task';

  @override
  String get ng_board_enable_plugin =>
      'Enable the bundled \"kanban\" plugin in Capabilities → Plugins on this gateway to activate its board router.';

  @override
  String get ng_board_filter => 'Filter tasks…';

  @override
  String get ng_board_all_assignees => 'All assignees';

  @override
  String get ng_board_unassigned => 'Unassigned';

  @override
  String get ng_board_running_by_profile => 'Running by profile';

  @override
  String get ng_board_select => 'Select';

  @override
  String ng_board_selected_chip(String count) {
    return 'Selected ($count)';
  }

  @override
  String get ng_board_locked_column => 'Managed column — drag drop disabled';

  @override
  String ng_board_add_to(String column) {
    return 'Add to $column';
  }

  @override
  String ng_board_collapse(String column) {
    return 'Collapse $column';
  }

  @override
  String ng_board_column_empty(String column) {
    return 'No $column tasks';
  }

  @override
  String get ng_board_drop_here => 'Drop or + task';

  @override
  String get ng_board_card_actions => 'Card actions';

  @override
  String get ng_board_open_details => 'Open details';

  @override
  String get ng_board_select_card => 'Select card';

  @override
  String ng_board_move_to(String column) {
    return 'Move to $column';
  }

  @override
  String get ng_board_parked => 'Parked';

  @override
  String ng_board_blocked_by(String count) {
    return 'Blocked by $count';
  }

  @override
  String get ng_board_goal_loop => 'Goal loop';

  @override
  String ng_board_selected(String count) {
    return '$count selected';
  }

  @override
  String get ng_board_move_menu => 'Move…';

  @override
  String get ng_board_assign_menu => 'Assign…';

  @override
  String get ng_board_new_board_title => 'New Kanban board';

  @override
  String get ng_board_slug => 'Slug (lowercase, e.g. release-v5)';

  @override
  String get ng_board_display_name => 'Display name';

  @override
  String get ng_board_linked_project => 'Linked project (optional)';

  @override
  String get ng_board_none => 'None';

  @override
  String get ng_board_default_workdir => 'Default workdir on host (optional)';

  @override
  String get ng_board_import_title => 'Import board archive';

  @override
  String get ng_board_import_path => 'Host .tar.gz archive path';

  @override
  String get ng_board_import => 'Import';

  @override
  String ng_board_edit_board(String board) {
    return 'Edit $board';
  }

  @override
  String get ng_board_name => 'Name';

  @override
  String get ng_board_description => 'Description';

  @override
  String get ng_board_workdir_clear => 'Default workdir (blank clears)';

  @override
  String get ng_board_boards => 'Kanban boards';

  @override
  String get ng_board_new_board => 'New board';

  @override
  String get ng_board_search_boards => 'Search boards…';

  @override
  String get ng_board_unpin => 'Unpin tab';

  @override
  String get ng_board_pin => 'Pin tab';

  @override
  String ng_board_archive_board_title(String board) {
    return 'Archive board $board?';
  }

  @override
  String ng_board_archive_board_body(String cards) {
    return 'The board and its $cards leave the board list. The gateway keeps an archive on its host.';
  }

  @override
  String get ng_board_edit_metadata => 'Edit metadata';

  @override
  String get ng_board_export => 'Export .tar.gz on host';

  @override
  String get ng_board_move_pin_left => 'Move pinned tab left';

  @override
  String get ng_board_archive_board => 'Archive board';

  @override
  String get ng_board_new_task_title => 'New Kanban task';

  @override
  String get ng_board_title_required => 'Title *';

  @override
  String get ng_board_spec => 'Spec & acceptance criteria';

  @override
  String get ng_board_estimate => 'Estimate';

  @override
  String ng_board_estimate_draft(String complexity, String tokens) {
    return 'Complexity $complexity (~$tokens tok — token estimate only, not a dollar-cost claim)';
  }

  @override
  String get ng_board_estimate_unavailable => 'Estimate unavailable';

  @override
  String get ng_board_initial_column => 'Initial column';

  @override
  String get ng_board_worker_assignee => 'Worker assignee';

  @override
  String get ng_board_parked_unassigned => 'Parked (unassigned)';

  @override
  String get ng_board_priority => 'Priority';

  @override
  String get ng_board_workspace => 'Workspace';

  @override
  String get ng_board_scratch => 'Scratch';

  @override
  String get ng_board_worktree => 'Git worktree';

  @override
  String get ng_board_shared_dir => 'Shared dir';

  @override
  String get ng_board_workspace_path => 'Host workspace path';

  @override
  String get ng_board_parent => 'Parent dependency (optional)';

  @override
  String get ng_board_skills => 'Pinned skills (comma-separated, optional)';

  @override
  String get ng_board_provider_override => 'Provider override';

  @override
  String get ng_board_model_override => 'Model override';

  @override
  String get ng_board_reasoning => 'Reasoning effort';

  @override
  String get ng_board_profile_default => 'Profile default';

  @override
  String get ng_board_xhigh => 'X-High';

  @override
  String get ng_board_goal_mode => 'Goal loop mode';

  @override
  String get ng_board_goal_turns => 'Goal max turns (blank = default)';

  @override
  String get ng_board_create_task => 'Create task';

  @override
  String get ng_board_orchestration_title => 'Orchestration & worker profiles';

  @override
  String ng_board_orchestrator(String profile) {
    return 'Orchestrator profile (resolved: $profile)';
  }

  @override
  String get ng_board_inherit_default => 'Inherit active default';

  @override
  String ng_board_default_assignee(String profile) {
    return 'Default assignee (resolved: $profile)';
  }

  @override
  String get ng_board_auto_decompose => 'Auto-decompose triage cards';

  @override
  String get ng_board_auto_decompose_help =>
      'Uses the configured kanban_decomposer model on triage tasks';

  @override
  String get ng_board_save_orchestration => 'Save orchestration';

  @override
  String get ng_board_worker_descriptions =>
      'Worker specialization descriptions';

  @override
  String ng_board_worker_label(String profile, String model, String skills) {
    return '@$profile ($model · $skills)';
  }

  @override
  String get ng_board_default_model => 'default model';

  @override
  String get ng_board_save_description => 'Save description';

  @override
  String get ng_board_auto_describe => 'Auto-describe from skills & persona';

  @override
  String get ng_board_manual_block => 'Manual operator block';

  @override
  String get ng_board_requested_review => 'Requested review';

  @override
  String ng_board_requeue_title(String task) {
    return 'Requeue $task?';
  }

  @override
  String get ng_board_requeue_body =>
      'A worker running this card is stopped and the card goes back to the queue.';

  @override
  String get ng_board_requeue => 'Requeue';

  @override
  String ng_board_reassign_title(String task, String profile) {
    return 'Reassign $task to @$profile?';
  }

  @override
  String get ng_board_reassign_body =>
      'This card is running: its worker is stopped first.';

  @override
  String get ng_board_reassign => 'Reassign';

  @override
  String ng_board_saved_task(String task) {
    return 'Saved task $task';
  }

  @override
  String get ng_board_commented_requeued => 'Posted comment and requeued task';

  @override
  String get ng_board_commented => 'Posted comment';

  @override
  String ng_board_requeued(String task) {
    return 'Requeued $task';
  }

  @override
  String get ng_board_decompose_failed => 'Decompose failed.';

  @override
  String ng_board_decompose_failed_reason(String reason) {
    return 'Decompose failed: $reason';
  }

  @override
  String ng_board_decomposed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Decomposed into $count child tasks',
      one: 'Decomposed into 1 child task',
    );
    return '$_temp0';
  }

  @override
  String get ng_board_no_children => 'No child tasks were created.';

  @override
  String ng_board_no_children_reason(String reason) {
    return 'No child tasks were created: $reason';
  }

  @override
  String ng_board_uploaded(String file) {
    return 'Uploaded $file';
  }

  @override
  String ng_board_linked_parent(String task) {
    return 'Linked parent $task';
  }

  @override
  String ng_board_unlinked_parent(String task) {
    return 'Removed parent link $task';
  }

  @override
  String get ng_board_task_load_failed => 'Unable to load task';

  @override
  String get ng_board_refresh_task => 'Refresh task';

  @override
  String get ng_board_tab_overview => 'Overview';

  @override
  String get ng_board_tab_comments => 'Comments & Links';

  @override
  String get ng_board_tab_runs => 'Runs & Log';

  @override
  String get ng_board_tab_events => 'Events';

  @override
  String get ng_board_decompose => 'Decompose';

  @override
  String get ng_board_attach => 'Attach file';

  @override
  String ng_board_estimate_task(
    String complexity,
    String tokens,
    String rationale,
  ) {
    return 'Estimate: $complexity · ~$tokens tokens ($rationale) — not a dollar-cost claim.';
  }

  @override
  String get ng_board_no_rationale => 'no rationale';

  @override
  String get ng_board_status => 'Status';

  @override
  String get ng_board_assignee => 'Assignee';

  @override
  String get ng_board_title_label => 'Title';

  @override
  String get ng_board_body => 'Body / specification';

  @override
  String get ng_board_save_changes => 'Save changes';

  @override
  String get ng_board_clear_model => 'Clear model override';

  @override
  String ng_board_blocked_reason(String reason) {
    return 'Blocked reason: $reason';
  }

  @override
  String ng_board_result(String result) {
    return 'Result: $result';
  }

  @override
  String ng_board_parents(String count) {
    return 'Blocked by (parents · $count)';
  }

  @override
  String get ng_board_add_parent => '+ Add parent';

  @override
  String ng_board_children(String count) {
    return 'Blocks (children · $count)';
  }

  @override
  String ng_board_attachments(String count) {
    return 'Attachments ($count)';
  }

  @override
  String get ng_board_worker => 'worker';

  @override
  String ng_board_comments(String count) {
    return 'Comments ($count)';
  }

  @override
  String get ng_board_comment_hint => 'Add comment / worker guidance';

  @override
  String get ng_board_post_comment => 'Post comment';

  @override
  String get ng_board_comment_requeue => 'Comment & requeue';

  @override
  String ng_board_runs(String count) {
    return 'Runs ($count)';
  }

  @override
  String get ng_board_no_runs => 'No worker runs recorded yet.';

  @override
  String ng_board_run_error(String error) {
    return 'Error: $error';
  }

  @override
  String ng_board_log_tail_truncated(String bytes) {
    return 'Worker log tail ($bytes B, truncated)';
  }

  @override
  String ng_board_log_tail(String bytes) {
    return 'Worker log tail ($bytes B)';
  }

  @override
  String get ng_board_refresh_log => 'Refresh log';

  @override
  String get ng_board_no_log => 'No worker log output.';

  @override
  String get ng_board_no_events => 'No events recorded.';

  @override
  String get ng_bots_room_unknown => 'unknown';

  @override
  String get ng_bots_room_blocked => 'blocked';

  @override
  String get ng_bots_room_working => 'working';

  @override
  String get ng_bots_room_running => 'running';

  @override
  String get ng_bots_room_idle => 'idle';

  @override
  String ng_board_run_title(String id, String profile, String outcome) {
    return 'Run #$id · @$profile · $outcome';
  }

  @override
  String get ng_bots_new_bot => 'New bot';

  @override
  String get ng_bots_new_bot_hint =>
      'A named teammate with its own memory, skills, and chat. It can message your other agents.';

  @override
  String get ng_bots_field_name => 'Name';

  @override
  String get ng_bots_field_title => 'Title';

  @override
  String get ng_bots_field_description => 'Description';

  @override
  String get ng_bots_description_hint => 'What should this bot help with?';

  @override
  String get ng_bots_name_invalid =>
      'Use lowercase letters, numbers, hyphens or underscores, starting with a letter or number (64 characters at most).';

  @override
  String ng_bots_name_taken(String name) {
    return 'An agent named “$name” already exists.';
  }

  @override
  String ng_bots_profile_id(String id) {
    return 'Profile id: $id';
  }

  @override
  String get ng_bots_advanced => 'Advanced — model, skills, toolsets, SOUL.md';

  @override
  String get ng_bots_clone_from => 'Clone from profile';

  @override
  String get ng_bots_clone_main => 'Main profile (default)';

  @override
  String get ng_bots_fresh_profile => 'Fresh profile (bundled skills)';

  @override
  String get ng_bots_create_empty => 'Create empty (skip bundled skills)';

  @override
  String get ng_bots_share_keys =>
      'Share keys & accounts with the main profile';

  @override
  String get ng_bots_provider => 'Provider';

  @override
  String get ng_bots_model => 'Model';

  @override
  String get ng_bots_model_pair => 'Enter both a provider and a model.';

  @override
  String get ng_bots_fallback_hint =>
      'Tried in order when this agent\'s model is unavailable.';

  @override
  String ng_bots_fallback_create_failed(String name) {
    return '$name was created, but its fallback models were not saved. Add them in Edit profile.';
  }

  @override
  String get ng_bots_soul =>
      'SOUL.md (optional — replaces the generated persona)';

  @override
  String get ng_bots_soul_edit => 'SOUL.md';

  @override
  String get ng_bots_creating => 'Creating…';

  @override
  String get ng_bots_create_bot => 'Create bot';

  @override
  String ng_bots_created(String name) {
    return 'Bot “$name” created';
  }

  @override
  String get ng_bots_look_failed =>
      'Its look was not saved on the gateway; set it in Edit profile.';

  @override
  String ng_bots_request_failed(String reason) {
    return 'The gateway did not take it ($reason).';
  }

  @override
  String get ng_bots_avatar_shape => 'Shape';

  @override
  String ng_bots_avatar_shape_n(int n) {
    return 'Shape $n';
  }

  @override
  String get ng_bots_avatar_colour => 'Colour';

  @override
  String ng_bots_avatar_colour_n(int n) {
    return 'Colour $n';
  }

  @override
  String get ng_bots_avatar_match_name => 'Match the name';

  @override
  String get ng_bots_avatar_upload => 'Choose an image…';

  @override
  String get ng_bots_avatar_remove => 'Remove image — use shape';

  @override
  String get ng_bots_avatar_too_large => 'Image too large (max 15 MB).';

  @override
  String get ng_bots_avatar_unreadable => 'That image could not be read.';

  @override
  String get ng_bots_edit_profile => 'Edit profile';

  @override
  String ng_bots_edit_description(String name, String profile) {
    return 'Appearance and role for $name ($profile).';
  }

  @override
  String ng_bots_advanced_failed(String reason) {
    return 'Could not load the profile settings ($reason).';
  }

  @override
  String get ng_bots_skills => 'Skills';

  @override
  String get ng_bots_toolsets => 'Toolsets';

  @override
  String get ng_bots_toolsets_hint =>
      'Leaving all (or none) checked keeps the default toolset behaviour.';

  @override
  String get ng_bots_mcp_servers => 'MCP servers';

  @override
  String get ng_bots_saving => 'Saving…';

  @override
  String get ng_bots_confirm_changes_title => 'Save these changes?';

  @override
  String get ng_bots_change_remove_image => 'Remove the bot’s picture';

  @override
  String get ng_bots_change_soul => 'Replace its SOUL.md';

  @override
  String ng_bots_change_turn_off(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Turn off $count skills, toolsets or MCP servers',
      one: 'Turn off 1 skill, toolset or MCP server',
    );
    return '$_temp0';
  }

  @override
  String ng_bots_updated(String name) {
    return '$name updated';
  }

  @override
  String ng_bots_sections_failed(String sections) {
    return 'Some sections failed: $sections';
  }

  @override
  String get ng_bots_model_confirm_title => 'Switch the model?';

  @override
  String get ng_bots_model_confirm_ok => 'Switch';

  @override
  String get ng_bots_model_not_switched => 'The model was not switched.';

  @override
  String get ng_bots_section_new => 'New section';

  @override
  String get ng_bots_section_new_ellipsis => 'New section…';

  @override
  String get ng_bots_section_name => 'Section name';

  @override
  String get ng_bots_section_name_hint => 'e.g. Clients';

  @override
  String get ng_bots_section_create => 'Create';

  @override
  String get ng_bots_section_rename => 'Rename section';

  @override
  String get ng_bots_section_delete => 'Delete section';

  @override
  String get ng_bots_section_move_up => 'Move up';

  @override
  String get ng_bots_section_move_down => 'Move down';

  @override
  String get ng_bots_section_unassigned => 'Unassigned';

  @override
  String ng_bots_section_options(String name) {
    return '$name section options';
  }

  @override
  String get ng_bots_section_empty =>
      'No bots here yet. Use Move to section on a bot.';

  @override
  String get ng_bots_section_move_to => 'Move to section';

  @override
  String get ng_bots_section_remove => 'Remove from section';

  @override
  String ng_bots_section_deleted(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted “$name” — $count bots moved to Unassigned',
      one: 'Deleted “$name” — 1 bot moved to Unassigned',
      zero: 'Deleted “$name”',
    );
    return '$_temp0';
  }

  @override
  String get ng_bots_undo => 'Undo';

  @override
  String ng_bots_section_move_failed(String reason) {
    return 'Could not move the bot ($reason).';
  }

  @override
  String ng_bots_bot_actions(String name) {
    return '$name actions';
  }

  @override
  String ng_bots_section_toggle(String name) {
    return 'Show or hide $name';
  }

  @override
  String
  get release_core_transcript_reader_this_passage_is_no_longer_in_the_loaded =>
      'This passage is no longer in the loaded window.';

  @override
  String get release_core_transcript_reader_loaded_prompts => 'Loaded prompts';

  @override
  String get release_core_transcript_reader_jump_to_latest => 'Jump to latest';

  @override
  String get release_core_transcript_reader_no_prompts_loaded =>
      'No prompts loaded';

  @override
  String get release_core_transcript_reader_find_in_loaded_messages =>
      'Find in loaded messages';

  @override
  String get release_core_transcript_reader_previous_match => 'Previous match';

  @override
  String get release_core_transcript_reader_next_match => 'Next match';

  @override
  String get release_core_transcript_reader_prompt_timeline =>
      'Prompt timeline';

  @override
  String get release_core_transcript_reader_close_find => 'Close find';

  @override
  String get release_core_session_organisation_organise_chats =>
      'Organise chats';

  @override
  String get release_core_session_organisation_show_model_and_usage =>
      'Show model and usage';

  @override
  String
  get release_core_session_files_view_connection_changed_reopen_files_on_the_new_connection =>
      'Connection changed. Reopen files on the new connection.';

  @override
  String
  get release_core_session_files_view_the_connection_or_session_changed_reopen_this_pane =>
      'The connection or session changed. Reopen this pane.';

  @override
  String
  get release_core_session_files_view_no_verified_host_working_directory_for_this_session =>
      'No verified host working directory for this session.';

  @override
  String
  get release_core_session_files_view_the_gateway_denied_this_operation =>
      'The gateway denied this operation.';

  @override
  String
  get release_core_session_files_view_this_gateway_does_not_support_this_operation =>
      'This gateway does not support this operation.';

  @override
  String
  get release_core_session_files_view_the_file_owner_or_working_directory_changed_reload =>
      'The file, owner or working directory changed. Reload and review.';

  @override
  String
  get release_core_session_files_view_the_gateway_returned_an_unsafe_path_or_invalid =>
      'The gateway returned an unsafe path or invalid file response.';

  @override
  String
  get release_core_session_files_view_workspace_access_requires_a_secure_gateway_connection =>
      'Workspace access requires a secure gateway connection.';

  @override
  String
  get release_core_session_files_view_gateway_unavailable_refresh_to_check_the_current_state =>
      'Gateway unavailable. Refresh to check the current state.';

  @override
  String
  get release_core_session_files_view_gateway_operation_could_not_be_confirmed =>
      'Gateway operation could not be confirmed.';

  @override
  String get release_core_session_files_view_git_status_unavailable =>
      'Git status unavailable.';

  @override
  String
  get release_core_session_files_view_change_this_chat_s_working_directory =>
      'Change this chat’s working directory?';

  @override
  String get release_core_session_files_view_absolute_gateway_directory =>
      'Absolute gateway directory';

  @override
  String get release_core_session_files_view_change_directory =>
      'Change directory';

  @override
  String get release_core_session_files_view_replace_gateway_file =>
      'Replace gateway file?';

  @override
  String
  release_core_session_files_view_only_if_the_file_still_matches_the_version(
    String path,
  ) {
    return '$path\n\nOnly if the file still matches the version you reviewed. A compatible host retains the displaced file for recovery.';
  }

  @override
  String get release_core_session_files_view_save_changes => 'Save changes';

  @override
  String
  get release_core_session_files_view_saved_and_verified_on_the_gateway =>
      'Saved and verified on the gateway.';

  @override
  String
  get release_core_session_files_view_guarded_saving_is_unavailable_on_this_gateway_your =>
      'Guarded saving is unavailable on this gateway. Your draft is still here.';

  @override
  String
  release_core_session_files_view_save_was_not_confirmed_your_draft_is_still(
    String reason,
  ) {
    return '$reason Save was not confirmed. Your draft is still here.';
  }

  @override
  String get release_core_session_files_view_review_current_gateway_version =>
      'Review current gateway version';

  @override
  String get release_core_session_files_view_discard_draft_and_reload =>
      'Discard draft and reload';

  @override
  String get release_core_session_files_view_keep_draft_against_this_version =>
      'Keep draft against this version';

  @override
  String get release_core_session_files_view_discard_unsaved_edits =>
      'Discard unsaved edits?';

  @override
  String get release_core_session_files_view_keep_editing => 'Keep editing';

  @override
  String get release_core_session_files_view_discard_edits => 'Discard edits';

  @override
  String get release_core_session_files_view_remote_working_directory =>
      'Remote working directory';

  @override
  String get release_core_session_files_view_change_working_directory =>
      'Change working directory';

  @override
  String get release_core_session_files_view_show_ignored_files =>
      'Show ignored files';

  @override
  String
  get release_core_session_files_view_gateway_does_not_report_ignored_status =>
      'Gateway does not report ignored status.';

  @override
  String get release_core_session_files_view_no_visible_entries =>
      'No visible entries';

  @override
  String get release_core_session_files_view_changed => 'Changed';

  @override
  String get release_core_session_files_view_ignored => 'Ignored';

  @override
  String release_core_session_files_view_actions_for(String name) {
    return 'Actions for $name';
  }

  @override
  String get release_core_session_files_view_copy_relative_path =>
      'Copy relative path';

  @override
  String get release_core_session_files_view_copy_gateway_path =>
      'Copy gateway path';

  @override
  String get release_core_session_files_view_attach_folder_reference =>
      'Attach folder reference';

  @override
  String get release_core_session_files_view_attach_file_reference =>
      'Attach file reference';

  @override
  String
  get release_core_session_files_view_preview_truncated_editing_disabled =>
      'Preview truncated — editing disabled.';

  @override
  String get release_core_session_files_view_select_lines => 'Select lines';

  @override
  String get release_core_session_files_view_review_gateway_version =>
      'Review gateway version';

  @override
  String get release_core_session_files_view_attach_selected_lines =>
      'Attach selected lines';

  @override
  String get release_core_session_files_view_binary_file_no_text_preview =>
      'Binary file — no text preview.';

  @override
  String get release_core_session_files_view_file_source => 'File source';

  @override
  String get release_core_session_files_view_close_session_files =>
      'Close session files';

  @override
  String get release_core_session_files_view_back_to_tree => 'Back to tree';

  @override
  String get release_core_session_files_view_session_files => 'Session files';

  @override
  String get release_core_session_files_view_git_review => 'Git review';

  @override
  String get release_core_session_files_view_refresh_tree => 'Refresh tree';

  @override
  String
  get release_core_gateway_queue_screen_this_connection_changed_reopen_its_chat =>
      'This connection changed. Reopen its chat.';

  @override
  String
  get release_core_gateway_queue_screen_disconnected_reconnect_the_chat_then_refresh =>
      'Disconnected. Reconnect the chat, then refresh.';

  @override
  String release_core_gateway_queue_screen_gateway_queue_unavailable(
    String reason,
  ) {
    return 'Gateway queue unavailable: $reason.';
  }

  @override
  String release_core_gateway_queue_screen_not_confirmed_nothing_was_resent(
    String reason,
  ) {
    return 'Not confirmed ($reason). Nothing was resent.';
  }

  @override
  String get release_core_gateway_queue_screen_gateway_confirmed_admission =>
      'Gateway confirmed admission.';

  @override
  String
  get release_core_gateway_queue_screen_edited_entry_admitted_at_the_end_of_the =>
      'Edited entry admitted at the end of the queue.';

  @override
  String get release_core_gateway_queue_screen_discard_unknown_outcome =>
      'Discard unknown outcome?';

  @override
  String get release_core_gateway_queue_screen_remove_this_entry =>
      'Remove this entry?';

  @override
  String
  get release_core_gateway_queue_screen_the_lost_turn_will_not_be_retried_waiting =>
      'The lost turn will not be retried. Waiting turns may now run.';

  @override
  String
  get release_core_gateway_queue_screen_if_the_gateway_has_just_started_this_entry =>
      'If the gateway has just started this entry, removing it can stop that turn.';

  @override
  String get release_core_gateway_queue_screen_keep => 'Keep';

  @override
  String get release_core_gateway_queue_screen_discard_and_resume =>
      'Discard and resume';

  @override
  String get release_core_gateway_queue_screen_remove_entry => 'Remove entry';

  @override
  String
  get release_core_gateway_queue_screen_lost_admission_resolved_it_was_not_resent =>
      'Lost admission resolved; it was not resent.';

  @override
  String get release_core_gateway_queue_screen_gateway_acknowledged_removal =>
      'Gateway acknowledged removal.';

  @override
  String get release_core_gateway_queue_screen_gateway_queue => 'Gateway queue';

  @override
  String get release_core_gateway_queue_screen_refresh_queue => 'Refresh queue';

  @override
  String get release_core_gateway_queue_screen_queue_paused_unknown_outcome =>
      'Queue paused: unknown outcome';

  @override
  String
  get release_core_gateway_queue_screen_review_the_lost_admission_before_resuming_nothing_is =>
      'Review the lost admission before resuming. Nothing is sent again.';

  @override
  String get release_core_gateway_queue_screen_no_pending_admissions =>
      'No pending admissions';

  @override
  String get release_core_gateway_queue_screen_discard => 'Discard…';

  @override
  String
  get release_core_gateway_queue_screen_gateway_acknowledged_the_steering_request =>
      'Gateway acknowledged the steering request.';

  @override
  String get release_core_gateway_queue_screen_steer_running_turn =>
      'Steer running turn';

  @override
  String get release_core_gateway_queue_screen_remove => 'Remove…';

  @override
  String get release_core_gateway_queue_screen_next_prompt => 'Next prompt';

  @override
  String get release_core_gateway_queue_screen_edit_queued_prompt =>
      'Edit queued prompt';

  @override
  String get release_core_gateway_queue_screen_submit_to_gateway_queue =>
      'Submit to gateway queue';

  @override
  String get release_core_gateway_queue_screen_save_at_queue_end =>
      'Save at queue end';

  @override
  String get release_core_gateway_queue_screen_cancel_edit => 'Cancel edit';

  @override
  String get release_core_git_review_pane_the_git_operation_did_not_complete =>
      'The Git operation did not complete.';

  @override
  String get release_core_git_review_pane_close_git_review =>
      'Close Git review';

  @override
  String get release_core_git_review_pane_pin_lane => 'Pin lane';

  @override
  String get release_core_git_review_pane_refresh_git_review =>
      'Refresh Git review';

  @override
  String get release_core_git_review_pane_uncommitted => 'Uncommitted';

  @override
  String get release_core_git_review_pane_last_turn => 'Last turn';

  @override
  String
  get release_core_git_review_pane_branch_and_last_turn_views_are_read_only =>
      'Branch and last-turn views are read-only.';

  @override
  String get release_core_git_review_pane_mark_head_as_the_turn_baseline =>
      'Mark HEAD as the turn baseline';

  @override
  String get release_core_git_review_pane_stage_all => 'Stage all';

  @override
  String get release_core_git_review_pane_discard_every_uncommitted_change =>
      'Discard every uncommitted change?';

  @override
  String
  get release_core_git_review_pane_tracked_files_return_to_head_and_untracked_files =>
      'Tracked files return to HEAD and untracked files in this session directory are removed.';

  @override
  String get release_core_git_review_pane_discard => 'Discard';

  @override
  String get release_core_git_review_pane_discard_all => 'Discard all';

  @override
  String get release_core_git_review_pane_unstage => 'Unstage';

  @override
  String get release_core_git_review_pane_stage => 'Stage';

  @override
  String get release_core_git_review_pane_discard_file => 'Discard file';

  @override
  String release_core_git_review_pane_discard_2(String path) {
    return 'Discard $path?';
  }

  @override
  String
  get release_core_git_review_pane_this_restores_the_committed_copy_or_removes_the =>
      'This restores the committed copy or removes the untracked file.';

  @override
  String get release_core_git_review_pane_commit_message => 'Commit message';

  @override
  String get release_core_git_review_pane_nothing_in_the_diff_to_summarise =>
      'Nothing in the diff to summarise.';

  @override
  String get release_core_git_review_pane_generate_message =>
      'Generate message';

  @override
  String get release_core_git_review_pane_commit => 'Commit';

  @override
  String get release_core_git_review_pane_commit_and_push => 'Commit and push';

  @override
  String get release_core_git_review_pane_push => 'Push';

  @override
  String get release_core_git_review_pane_create_pull_request =>
      'Create pull request';

  @override
  String get release_core_git_review_pane_pull_request_ready =>
      'Pull request ready';

  @override
  String get release_core_git_review_pane_ask_hermes_to_ship =>
      'Ask Hermes to ship';

  @override
  String get release_core_git_review_pane_gh_is_authenticated_on_this_gateway =>
      'gh is authenticated on this gateway.';

  @override
  String
  get release_core_git_review_pane_install_the_github_cli_gh_and_sign_in =>
      'Install the GitHub CLI (gh) and sign in to open PRs';

  @override
  String get release_core_git_review_pane_worktrees => 'Worktrees';

  @override
  String get release_core_git_review_pane_main => 'Main';

  @override
  String release_core_git_review_pane_follow(String branch) {
    return 'Follow $branch?';
  }

  @override
  String
  get release_core_git_review_pane_the_session_working_directory_becomes_this_worktree_unless =>
      'The session working directory becomes this worktree unless the lane is pinned.';

  @override
  String get release_core_git_review_pane_follow_2 => 'Follow';

  @override
  String release_core_git_review_pane_remove(String branch) {
    return 'Remove $branch?';
  }

  @override
  String get release_core_git_review_pane_the_worktree_directory_is_removed =>
      'The worktree directory is removed.';

  @override
  String get release_core_git_review_pane_remove_2 => 'Remove';

  @override
  String get release_core_git_review_pane_new_worktree_name =>
      'New worktree name';

  @override
  String get release_core_git_review_pane_new_branch => 'New branch';

  @override
  String get release_core_git_review_pane_base_branch => 'Base branch';

  @override
  String get release_core_git_review_pane_create_worktree => 'Create worktree';

  @override
  String get release_core_git_review_pane_existing_branch => 'Existing branch';

  @override
  String get release_core_git_review_pane_convert_branch_to_worktree =>
      'Convert branch to worktree';

  @override
  String get release_core_git_review_pane_switch_branch => 'Switch branch';

  @override
  String
  get release_core_git_review_pane_this_gateway_does_not_support_that_git_operation =>
      'This gateway does not support that Git operation.';

  @override
  String
  get release_core_git_review_pane_git_needs_the_session_directory_on_the_local =>
      'Git needs the session directory on the local terminal backend.';

  @override
  String
  get release_core_git_review_pane_the_gateway_refused_the_git_operation =>
      'The gateway refused the Git operation.';

  @override
  String
  get release_core_git_review_pane_the_session_changed_refresh_and_try_again =>
      'The session changed. Refresh and try again.';

  @override
  String
  get release_core_git_review_pane_this_review_is_no_longer_the_selected_session =>
      'This review is no longer the selected session.';

  @override
  String
  get release_core_git_review_pane_the_gateway_returned_an_unexpected_git_result =>
      'The gateway returned an unexpected Git result.';

  @override
  String
  get release_core_git_review_pane_git_review_requires_the_gateway_transport =>
      'Git review requires the gateway transport.';

  @override
  String get release_core_client_held_queue_bar_resume => 'Resume';

  @override
  String get release_core_client_held_queue_bar_send_queued_prompt =>
      'Send queued prompt';

  @override
  String get release_core_client_held_queue_bar_edit_unsent_prompt =>
      'Edit unsent prompt';

  @override
  String get release_core_client_held_queue_bar_remove_unsent_prompt =>
      'Remove unsent prompt';

  @override
  String get release_core_workspace_discovery_view_repository_discovery =>
      'Repository discovery';

  @override
  String get release_core_workspace_discovery_view_refresh_results =>
      'Refresh results';

  @override
  String release_core_workspace_discovery_view_hide(String path) {
    return 'Hide $path';
  }

  @override
  String
  get release_core_workspace_discovery_view_invalid_path_or_discovery_data_use_absolute_server =>
      'Invalid path or discovery data. Use absolute server paths without . or .. components.';

  @override
  String
  get release_core_workspace_discovery_view_this_gateway_does_not_support_repository_discovery =>
      'This gateway does not support repository discovery.';

  @override
  String
  get release_core_workspace_discovery_view_the_gateway_denied_access_to_repository_discovery =>
      'The gateway denied access to repository discovery.';

  @override
  String
  get release_core_workspace_discovery_view_the_connection_changed_reopen_discovery_on_the_current =>
      'The connection changed. Reopen discovery on the current gateway.';

  @override
  String
  get release_core_workspace_discovery_view_the_displayed_settings_have_changed_refresh_before_trying =>
      'The displayed settings have changed. Refresh before trying again.';

  @override
  String
  get release_core_workspace_discovery_view_could_not_load_or_verify_discovery_settings_refresh =>
      'Could not load or verify discovery settings. Refresh to try again.';

  @override
  String release_core_workspace_discovery_view_repositories_shown_of(
    int visible,
    int total,
  ) {
    return 'Repositories shown: $visible of $total';
  }

  @override
  String
  get release_core_workspace_discovery_view_the_gateway_returned_no_repositories =>
      'The gateway returned no repositories.';

  @override
  String
  get release_core_workspace_discovery_view_no_repositories_match_your_device_filters =>
      'No repositories match your device filters.';

  @override
  String get release_core_workspace_discovery_view_gateway_scan_policy =>
      'Gateway scan policy';

  @override
  String
  get release_core_workspace_discovery_view_this_gateway_did_not_report_a_scan_policy =>
      'This gateway did not report a scan policy.';

  @override
  String
  get release_core_workspace_discovery_view_to_scan_folders_configure_repository_scanning_in_the =>
      'To scan folders, configure repository scanning in the gateway profile’s Desktop settings.';

  @override
  String
  get release_core_workspace_discovery_view_results_can_include_cached_repositories_and_repositories_with =>
      'Results can include cached repositories and repositories with sessions. A scan does not guarantee that every folder was reached.';

  @override
  String get release_core_workspace_discovery_view_scan_gateway_roots =>
      'Scan gateway roots';

  @override
  String
  get release_core_workspace_discovery_view_filter_results_on_this_device =>
      'Filter results on this device';

  @override
  String
  get release_core_workspace_discovery_view_only_this_discovery_list_changes_not_the_gateway =>
      'Only this discovery list changes, not the gateway scan.';

  @override
  String get release_core_workspace_discovery_view_include_subtrees_empty_all =>
      'Include subtrees (empty = all)';

  @override
  String get release_core_workspace_discovery_view_exclude_subtrees =>
      'Exclude subtrees';

  @override
  String get release_core_workspace_discovery_view_apply_filters =>
      'Apply filters';

  @override
  String release_core_workspace_discovery_view_hidden_repositories(int count) {
    return 'Hidden repositories ($count)';
  }

  @override
  String get release_core_workspace_discovery_view_undo_hide => 'Undo hide';

  @override
  String
  get release_core_workspace_discovery_view_one_absolute_server_path_per_line =>
      'One absolute server path per line';

  @override
  String get release_core_project_settings_view_project_settings =>
      'Project settings';

  @override
  String
  get release_core_project_settings_view_the_gateway_did_not_confirm_the_selected_project =>
      'The gateway did not confirm the selected project or change. Review the settings before trying again.';

  @override
  String
  get release_core_project_settings_view_could_not_verify_these_settings_use_one_absolute =>
      'Could not verify these settings. Use one absolute server folder path per line, without . or .. components.';

  @override
  String get release_core_project_settings_view_set_active => 'Set active';

  @override
  String get release_core_project_settings_view_icon => 'Icon';

  @override
  String get release_core_project_settings_view_folder => 'Folder';

  @override
  String get release_core_project_settings_view_repository => 'Repository';

  @override
  String get release_core_project_settings_view_rocket => 'Rocket';

  @override
  String get release_core_project_settings_view_star => 'Star';

  @override
  String get release_core_project_settings_view_book => 'Book';

  @override
  String get release_core_project_settings_view_terminal => 'Terminal';

  @override
  String get release_core_project_settings_view_colour => 'Colour';

  @override
  String get release_core_project_settings_view_primary_folder =>
      'Primary folder';

  @override
  String get release_core_project_settings_view_server_folder_paths =>
      'Server folder paths';

  @override
  String
  get release_core_project_settings_view_one_absolute_path_per_line_existing_folders_are =>
      'One absolute path per line. Existing folders are kept.';

  @override
  String get release_core_project_settings_view_add_folders => 'Add folders';

  @override
  String release_core_project_settings_view_choose(String label) {
    return 'Choose $label';
  }

  @override
  String
  get release_core_prepared_image_recovery_wait_for_an_empty_draft_before_restoring =>
      'Wait for an empty draft before restoring.';

  @override
  String
  get release_core_prepared_image_recovery_no_unacknowledged_image_drafts_in_this_chat =>
      'No unacknowledged image drafts in this chat.';

  @override
  String get release_core_prepared_image_recovery_unacknowledged_image_drafts =>
      'Unacknowledged image drafts';

  @override
  String
  get release_core_prepared_image_recovery_the_gateway_may_already_have_received_these_restore =>
      'The gateway may already have received these. Restore to review; nothing is sent.';

  @override
  String get release_core_prepared_image_recovery_image_draft => 'Image draft';

  @override
  String get release_core_prepared_image_recovery_discard_local_copy =>
      'Discard local copy';

  @override
  String
  get release_core_prepared_image_recovery_discard_this_local_image_draft =>
      'Discard this local image draft?';

  @override
  String
  get release_core_prepared_image_recovery_image_draft_recovery_is_unavailable =>
      'Image draft recovery is unavailable.';

  @override
  String get release_core_prepared_image_recovery_recover_image_draft =>
      'Recover image draft…';

  @override
  String get release_core_session_search_mode_menu_could_not_save_search_mode =>
      'Could not save search mode.';

  @override
  String get release_core_projects_pane_discover_repositories =>
      'Discover repositories';

  @override
  String
  get release_core_projects_pane_project_created_but_the_gateway_did_not_confirm =>
      'Project created, but the gateway did not confirm its idea.';

  @override
  String get release_core_projects_pane_project_idea_optional =>
      'Project idea (optional)';

  @override
  String
  get release_core_projects_pane_saved_in_the_project_description_not_a_file =>
      'Saved in the project description, not a file.';

  @override
  String get release_core_project_detail_screen_new_chat_in_this_lane =>
      'New chat in this lane';

  @override
  String get release_core_project_detail_screen_review_git => 'Review Git';

  @override
  String get release_core_more_pane_gateway_fleet => 'Gateway fleet';

  @override
  String
  get release_core_more_pane_connected_sessions_hermes_cloud_and_desktop_webapp =>
      'Connected sessions, Hermes Cloud and Desktop Webapp';

  @override
  String get release_core_more_pane_use_dashboard_sign_in_for_a_named_profile =>
      'Use dashboard sign-in for a named profile. This legacy API cannot confirm which profile owns chat history.';

  @override
  String get release_core_more_pane_capabilities => 'Capabilities';

  @override
  String
  get release_core_more_pane_install_and_govern_skills_plugins_connectors_and_tool =>
      'Install and govern skills, plugins, connectors and tool backends';

  @override
  String get release_core_more_pane_browser_vault => 'Browser vault';

  @override
  String
  get release_core_more_pane_site_logins_addresses_cards_and_credential_sources =>
      'Site logins, addresses, cards and credential sources';

  @override
  String get release_core_more_pane_agent_policy => 'Agent policy';

  @override
  String
  get release_core_more_pane_approvals_checkpoints_browser_access_and_shared_metrics =>
      'Approvals, checkpoints, browser access and shared metrics';

  @override
  String get release_core_more_pane_remote_logs_health_maintenance_and_update =>
      'Remote logs, health, maintenance and update';

  @override
  String get release_core_more_pane_schedules => 'Schedules';

  @override
  String get release_core_more_pane_all_profiles_blueprints_catch_up_and_stop =>
      'All profiles, blueprints, catch-up and stop';

  @override
  String get release_core_more_pane_memory_graph => 'Memory graph';

  @override
  String get release_core_more_pane_timeline_edits_and_memory_providers =>
      'Timeline, edits and memory providers';

  @override
  String get release_core_more_pane_providers_and_routes =>
      'Providers and routes';

  @override
  String get release_core_more_pane_keys_endpoints_delegation_and_mixtures =>
      'Keys, endpoints, delegation and mixtures';

  @override
  String get release_core_more_pane_credits_and_plans => 'Credits and plans';

  @override
  String
  get release_core_more_pane_consented_nous_billing_when_the_account_allows_it =>
      'Consented Nous billing when the account allows it';

  @override
  String
  get release_core_fleet_screen_this_gateway_does_not_offer_this_service =>
      'This gateway does not offer this service.';

  @override
  String
  get release_core_fleet_screen_sign_in_or_permission_required_on_this_gateway =>
      'Sign-in or permission required on this gateway.';

  @override
  String get release_core_fleet_screen_a_secure_gateway_address_is_required =>
      'A secure gateway address is required.';

  @override
  String
  get release_core_fleet_screen_the_owner_changed_refresh_before_continuing =>
      'The owner changed. Refresh before continuing.';

  @override
  String
  get release_core_fleet_screen_could_not_verify_the_operation_check_the_gateway =>
      'Could not verify the operation. Check the gateway and refresh.';

  @override
  String get release_core_fleet_screen_verified_ssh => 'Verified SSH';

  @override
  String
  get release_core_fleet_screen_confirm_a_host_key_inspect_a_remote_service =>
      'Confirm a host key, inspect a remote service or open its shell';

  @override
  String get release_core_fleet_screen_cloud_and_desktop_webapp =>
      'Cloud and Desktop Webapp';

  @override
  String get release_core_fleet_screen_register_an_existing_gateway_or_webapp =>
      'Register an existing gateway or Webapp';

  @override
  String
  get release_core_fleet_screen_sign_in_to_its_address_nothing_is_hosted =>
      'Sign in to its address. Nothing is hosted on this device.';

  @override
  String get release_core_fleet_screen_fleet_updates => 'Fleet updates';

  @override
  String get release_core_fleet_screen_refresh_roster => 'Refresh roster';

  @override
  String release_core_fleet_screen_disconnect(String gateway) {
    return 'Disconnect $gateway';
  }

  @override
  String get release_core_fleet_screen_open_this_gateway_on_launch =>
      'Open this gateway on launch';

  @override
  String
  get release_core_fleet_screen_primary_for_ares_does_not_change_the_last =>
      'Primary for Ares; does not change the last-used gateway.';

  @override
  String get release_core_fleet_screen_reconnect_in_fleet_on_launch =>
      'Reconnect in fleet on launch';

  @override
  String get release_core_fleet_screen_no_sessions_for_this_profile =>
      'No sessions for this profile.';

  @override
  String get release_core_fleet_screen_more_sessions => 'More sessions';

  @override
  String get release_core_fleet_screen_this_gateway_was_disconnected =>
      'This gateway was disconnected.';

  @override
  String
  get release_core_fleet_screen_some_conversation_data_could_not_be_loaded =>
      'Some conversation data could not be loaded.';

  @override
  String get release_core_fleet_screen_message_this_session =>
      'Message this session';

  @override
  String get release_core_fleet_screen_send_to_this_session =>
      'Send to this session';

  @override
  String get release_core_fleet_updates_screen_update_these_remote_gateways =>
      'Update these remote gateways?';

  @override
  String
  release_core_fleet_updates_screen_this_can_restart_the_backend_and_interrupt_other(
    String gateways,
  ) {
    return 'This can restart the backend and interrupt other users. It will not update Ares.\n\n$gateways';
  }

  @override
  String get release_core_fleet_updates_screen_update_listed_gateways =>
      'Update listed gateways';

  @override
  String
  get release_core_fleet_updates_screen_checks_connected_gateways_cloud_is_platform_managed_entries =>
      'Checks connected gateways. Cloud is platform-managed; entries without enrollment provenance are excluded.';

  @override
  String get release_core_fleet_updates_screen_check_connected_gateways =>
      'Check connected gateways';

  @override
  String get release_core_fleet_updates_screen_read_update_receipt =>
      'Read update receipt';

  @override
  String get release_core_fleet_updates_screen_review_eligible_updates =>
      'Review eligible updates';

  @override
  String
  get release_core_fleet_webapp_screen_account_changed_reopen_this_page =>
      'Account changed. Reopen this page.';

  @override
  String
  get release_core_fleet_webapp_screen_set_the_webapp_s_primary_gateway =>
      'Set the Webapp’s primary gateway?';

  @override
  String
  release_core_fleet_webapp_screen_this_changes_the_shared_registry_not_the_last(
    String webapp,
    String gateway,
    String id,
  ) {
    return '$webapp → $gateway ($id)\nThis changes the shared registry, not the last-used gateway.';
  }

  @override
  String get release_core_fleet_webapp_screen_set_primary => 'Set primary';

  @override
  String get release_core_fleet_webapp_screen_serving_profile =>
      'Serving profile';

  @override
  String get release_core_fleet_webapp_screen_hermes_cloud => 'Hermes Cloud';

  @override
  String get release_core_fleet_webapp_screen_discover_signed_in_agents =>
      'Discover signed-in agents';

  @override
  String release_core_fleet_webapp_screen_organisation(String organisation) {
    return 'Organisation: $organisation';
  }

  @override
  String get release_core_fleet_webapp_screen_no_agents_available =>
      'No agents available.';

  @override
  String get release_core_fleet_webapp_screen_existing_desktop_webapp =>
      'Existing Desktop Webapp';

  @override
  String
  get release_core_fleet_webapp_screen_check_gateway_and_web_access_status =>
      'Check gateway and Web Access status';

  @override
  String
  get release_core_fleet_webapp_screen_these_settings_belong_to_the_machine_serving_this =>
      'These settings belong to the machine serving this Webapp. Publishing and restarts are not remote actions.';

  @override
  String get release_core_fleet_webapp_screen_read_webapp_gateway_registry =>
      'Read Webapp gateway registry';

  @override
  String get release_core_fleet_webapp_screen_last_used => 'Last used';

  @override
  String get release_core_fleet_webapp_screen_primary => 'Primary';

  @override
  String release_core_fleet_webapp_screen_set_primary_2(String gateway) {
    return 'Set primary: $gateway';
  }

  @override
  String get release_core_fleet_webapp_screen_read_shared_display_preferences =>
      'Read shared display preferences';

  @override
  String
  get release_core_fleet_webapp_screen_chat_text_direction_on_this_webapp_and_desktop =>
      'Chat text direction on this Webapp and Desktop';

  @override
  String release_core_schedule_desk_screen_created_on(
    String job,
    String profile,
  ) {
    return 'Created $job on $profile.';
  }

  @override
  String
  get release_core_schedule_desk_screen_the_list_covers_every_profile_on_this_gateway =>
      'The list covers every profile on this gateway. Stop, pause, catch-up, delivery and blueprints are sent to the job\'s owning profile.';

  @override
  String get release_core_schedule_desk_screen_a_run_is_in_progress =>
      'A run is in progress';

  @override
  String get release_core_schedule_desk_screen_no_current_run =>
      'No current run';

  @override
  String release_core_schedule_desk_screen_stop_requested_for(String job) {
    return 'Stop requested for $job.';
  }

  @override
  String release_core_schedule_desk_screen_no_run_was_in_flight_for(
    String job,
  ) {
    return 'No run was in flight for $job.';
  }

  @override
  String get release_core_schedule_desk_screen_stop_current_run =>
      'Stop current run';

  @override
  String get release_core_schedule_desk_screen_pause_future_runs =>
      'Pause future runs';

  @override
  String get release_core_schedule_desk_screen_resume_future_runs =>
      'Resume future runs';

  @override
  String get release_core_schedule_desk_screen_catch_up_default =>
      'Catch-up default';

  @override
  String get release_core_schedule_desk_screen_run_one_missed =>
      'Run one missed';

  @override
  String get release_core_schedule_desk_screen_skip_missed => 'Skip missed';

  @override
  String get release_core_schedule_desk_screen_blueprint_recipes =>
      'Blueprint recipes';

  @override
  String get release_core_schedule_desk_screen_profile_for_the_new_job =>
      'Profile for the new job';

  @override
  String release_core_schedule_desk_screen_create(String blueprint) {
    return 'Create $blueprint';
  }

  @override
  String get release_core_schedule_desk_screen_loading_delivery_targets =>
      'Loading delivery targets';

  @override
  String release_core_schedule_desk_screen_no_home_channel(String target) {
    return '$target (no home channel)';
  }

  @override
  String release_core_memory_graph_screen_edit(String label) {
    return 'Edit $label';
  }

  @override
  String get release_core_memory_graph_screen_content => 'Content';

  @override
  String get release_core_memory_graph_screen_archive_skill => 'Archive skill';

  @override
  String get release_core_memory_graph_screen_delete_memory => 'Delete memory';

  @override
  String release_core_memory_graph_screen_archive_on_it_can_be_restored_on_the(
    String label,
    String profile,
  ) {
    return 'Archive $label on $profile? It can be restored on the host with the Curator.';
  }

  @override
  String release_core_memory_graph_screen_delete_from_this_removes_that_memory(
    String label,
    String profile,
  ) {
    return 'Delete $label from $profile? This removes that memory.';
  }

  @override
  String get release_core_memory_graph_screen_filter => 'Filter';

  @override
  String get release_core_memory_graph_screen_timeline => 'Timeline';

  @override
  String get release_core_memory_graph_screen_play_timeline => 'Play timeline';

  @override
  String get release_core_memory_graph_screen_layout_code => 'Layout code';

  @override
  String get release_core_memory_graph_screen_external_memory_providers =>
      'External memory providers';

  @override
  String
  get release_core_memory_graph_screen_a_value_is_stored_leave_blank_to_keep =>
      'A value is stored. Leave blank to keep it.';

  @override
  String get release_core_memory_graph_screen_save_provider => 'Save provider';

  @override
  String release_core_workspace_profiles_screen_applies_to(String profile) {
    return 'Applies to: $profile';
  }

  @override
  String get release_core_workspace_profiles_screen_choose_another_profile =>
      'Choose another profile';

  @override
  String
  get release_core_workspace_profiles_screen_could_not_verify_the_selected_profile_on_this =>
      'Could not verify the selected profile on this gateway.';

  @override
  String get release_core_workspace_profiles_screen_create_profile =>
      'Create profile';

  @override
  String get release_core_workspace_profiles_screen_new_profile_id =>
      'New profile ID';

  @override
  String get release_core_assets_screen_links => 'Links';

  @override
  String get release_core_workspace_picker_no_matching_items =>
      'No matching items.';

  @override
  String get release_core_workspace_picker_save_layout => 'Save layout';

  @override
  String get release_core_workspace_picker_layout_name => 'Layout name';

  @override
  String
  get release_core_workspace_popout_this_chat_already_has_a_pop_out_window =>
      'This chat already has a pop-out window.';

  @override
  String
  get release_core_workspace_popout_could_not_open_this_saved_chat_check_the =>
      'Could not open this saved chat. Check the connection and try again.';

  @override
  String
  get release_core_popout_bootstrap_use_the_main_window_to_change_your_connection =>
      'Use the main window to change your connection.';

  @override
  String get release_core_guarded_save_refused =>
      'This file can\'t be saved by the gateway';

  @override
  String get release_core_guarded_save_unavailable =>
      'Guarded saving isn\'t available on this gateway';

  @override
  String release_core_git_files_changed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files changed this turn',
      one: '1 file changed this turn',
    );
    return '$_temp0';
  }

  @override
  String release_core_git_entries_omitted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count Git entries were left out because they were not safe to show.',
      one: '1 Git entry was left out because it was not safe to show.',
    );
    return '$_temp0';
  }

  @override
  String get release_core_git_staged => 'Staged';

  @override
  String get release_core_session_sort_recent => 'Recent activity';

  @override
  String get release_core_session_sort_created => 'Newest created';

  @override
  String get release_core_session_sort_status => 'Running first';

  @override
  String get release_core_session_sort_tokens => 'Most tokens';

  @override
  String get release_core_session_sort_cost => 'Highest cost';

  @override
  String get release_core_session_group_standard => 'Default grouping';

  @override
  String get release_core_session_group_status => 'Group by status';

  @override
  String get release_core_session_group_project => 'Group by project';

  @override
  String release_core_session_tokens(int count) {
    return '$count tokens';
  }

  @override
  String release_core_search_gateway_mode(String mode) {
    return '$mode (gateway)';
  }

  @override
  String release_core_search_mode_tooltip(String label, String mode) {
    return '$label: $mode';
  }

  @override
  String get release_core_image_recovery_new_turn =>
      'Sending creates a new turn';

  @override
  String release_core_image_recovery_metadata(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images · $date',
      one: '1 image · $date',
    );
    return '$_temp0';
  }

  @override
  String release_core_discovery_scanning(String state) {
    return 'Scanning: $state';
  }

  @override
  String get release_core_discovery_enabled => 'enabled';

  @override
  String get release_core_discovery_disabled => 'disabled';

  @override
  String get release_core_discovery_none => 'none';

  @override
  String release_core_discovery_roots(String paths) {
    return 'Scan roots: $paths';
  }

  @override
  String release_core_discovery_excluded(String paths) {
    return 'Excluded subtrees: $paths';
  }

  @override
  String release_core_discovery_repository_sessions(String path, int count) {
    return '$path\nSessions: $count';
  }

  @override
  String get release_core_projects_local_only =>
      'This Hermes gateway is older than server-side projects, so chats stay grouped on this device only. Update Hermes to share the same projects across your devices.';

  @override
  String get release_core_fleet_no_address => 'No gateway address yet';

  @override
  String release_core_fleet_diagnostics(String version, String access) {
    return 'Gateway $version · $access';
  }

  @override
  String get release_core_schedule_builtin => 'built-in';

  @override
  String get release_core_memory_gateway_profile => 'gateway';

  @override
  String release_core_memory_profile_summary(String profile, String gateway) {
    return 'Profile $profile on $gateway. The share code stores zoom, time and filters only.';
  }

  @override
  String release_core_memory_layers_summary(
    int memoryBytes,
    int userBytes,
    String provider,
  ) {
    return 'Built-in memory $memoryBytes bytes, user $userBytes bytes. Active provider $provider.';
  }

  @override
  String get release_core_memory_kind_all => 'All';

  @override
  String get release_core_memory_kind_skill => 'Skills';

  @override
  String get release_core_memory_kind_memory => 'Memory';

  @override
  String get release_core_workspace_failure_stale => 'connection changed';

  @override
  String get release_core_workspace_failure_unbound =>
      'no verified working directory';

  @override
  String get release_core_workspace_failure_denied => 'permission denied';

  @override
  String get release_core_workspace_failure_ineligible =>
      'operation not allowed for this file';

  @override
  String get release_core_workspace_failure_unsupported =>
      'not supported by this gateway';

  @override
  String get release_core_workspace_failure_mismatch => 'remote state changed';

  @override
  String get release_core_workspace_failure_invalid =>
      'invalid gateway response';

  @override
  String get release_core_workspace_failure_insecure =>
      'secure connection required';

  @override
  String get release_core_workspace_failure_unavailable =>
      'gateway unavailable';

  @override
  String get release_core_queue_state_queued => 'Queued';

  @override
  String get release_core_queue_state_started => 'Started';

  @override
  String get release_core_queue_state_unknown => 'Unknown outcome';

  @override
  String get release_core_unknown_state => 'Unknown';

  @override
  String get release_core_fleet_state_idle => 'Offline';

  @override
  String get release_core_fleet_state_connected => 'Connected';

  @override
  String get release_core_fleet_state_reconnecting => 'Reconnecting…';

  @override
  String get release_core_fleet_state_sessionExpired => 'Signed out';

  @override
  String get release_core_fleet_state_failed => 'Connection failed';

  @override
  String release_core_workspace_operation_failed(String reason) {
    return 'Gateway operation could not be confirmed: $reason.';
  }

  @override
  String get release_core_workspace_invalid_data =>
      'The data or input could not be verified. Review it and try again.';

  @override
  String
  get release_core_parallel_workspace_layout_changed_in_this_window_but_could_not =>
      'Layout changed in this window but could not be saved.';

  @override
  String get release_core_parallel_workspace_first_pane => 'First pane';

  @override
  String get release_core_parallel_workspace_second_pane => 'Second pane';

  @override
  String get release_core_parallel_workspace_unavailable_page =>
      'Unavailable page';

  @override
  String release_core_parallel_workspace_close_a_tab_first_maximum(
    String maximum,
  ) {
    return 'Close a tab first (maximum $maximum).';
  }

  @override
  String get release_core_parallel_workspace_dock_beside_current_pane =>
      'Dock beside current pane';

  @override
  String get release_core_parallel_workspace_add_chat => 'Add chat';

  @override
  String
  get release_core_parallel_workspace_action_failed_check_the_connection_and_try_again =>
      'Action failed. Check the connection and try again.';

  @override
  String
  get release_core_parallel_workspace_close_a_tab_before_reopening_another =>
      'Close a tab before reopening another.';

  @override
  String release_core_parallel_workspace_replace_layout(String name) {
    return 'Replace layout “$name”?';
  }

  @override
  String
  get release_core_parallel_workspace_layout_limit_reached_replace_an_existing_layout =>
      'Layout limit reached. Replace an existing layout.';

  @override
  String get release_core_parallel_workspace_restore_layout => 'Restore layout';

  @override
  String get release_core_parallel_workspace_workspace_options =>
      'Workspace options';

  @override
  String get release_core_parallel_workspace_dock_another_pane =>
      'Dock another pane';

  @override
  String get release_core_parallel_workspace_swap_panes => 'Swap panes';

  @override
  String get release_core_parallel_workspace_undock_second_pane =>
      'Undock second pane';

  @override
  String get release_core_parallel_workspace_arrange_side_by_side =>
      'Arrange side by side';

  @override
  String get release_core_parallel_workspace_arrange_top_to_bottom =>
      'Arrange top to bottom';

  @override
  String release_core_parallel_workspace_change_split_size(String percent) {
    return 'Change split size ($percent%)';
  }

  @override
  String get release_core_parallel_workspace_focus_pane_full_screen =>
      'Focus pane full screen';

  @override
  String get release_core_parallel_workspace_open_chat_in_new_window =>
      'Open chat in new window';

  @override
  String get release_core_parallel_workspace_hide_pane_keep_running =>
      'Hide pane (keep running)';

  @override
  String get release_core_parallel_workspace_previous_tab => 'Previous tab';

  @override
  String get release_core_parallel_workspace_next_tab => 'Next tab';

  @override
  String get release_core_parallel_workspace_move_tab_left => 'Move tab left';

  @override
  String get release_core_parallel_workspace_move_tab_right => 'Move tab right';

  @override
  String get release_core_parallel_workspace_reload_current_tab =>
      'Reload current tab';

  @override
  String get release_core_parallel_workspace_close_tab => 'Close tab';

  @override
  String get release_core_parallel_workspace_close_other_tabs =>
      'Close other tabs';

  @override
  String get release_core_parallel_workspace_close_tabs_to_the_right =>
      'Close tabs to the right';

  @override
  String get release_core_parallel_workspace_close_all_tabs => 'Close all tabs';

  @override
  String get release_core_parallel_workspace_reopen_closed_tab =>
      'Reopen closed tab';

  @override
  String get release_core_parallel_workspace_save_named_layout =>
      'Save named layout';

  @override
  String get release_core_parallel_workspace_restore_named_layout =>
      'Restore named layout';

  @override
  String get release_core_parallel_workspace_refresh_chat_list =>
      'Refresh chat list';

  @override
  String get release_core_parallel_workspace_workspace_tools =>
      'Workspace tools';

  @override
  String get release_core_parallel_workspace_choose_a_chat_for_this_pane =>
      'Choose a chat for this pane';

  @override
  String release_core_parallel_workspace_choose_chat_for(String pane) {
    return 'Choose chat for $pane';
  }

  @override
  String get release_core_parallel_workspace_add_a_chat_to_start_a_workspace =>
      'Add a chat to start a workspace.';

  @override
  String get release_core_parallel_workspace_select_a_tab_to_show_its_pane =>
      'Select a tab to show its pane.';

  @override
  String get release_core_parallel_workspace_parallel_workspace =>
      'Parallel workspace';

  @override
  String get release_core_parallel_workspace_show_workspace => 'Show workspace';

  @override
  String get release_core_parallel_workspace_could_not_load_chats_retry =>
      'Could not load chats. Retry';

  @override
  String release_core_parallel_workspace_close(String pane) {
    return 'Close $pane';
  }

  @override
  String release_core_parallel_workspace_switch_pane(String pane) {
    return 'Switch pane: $pane';
  }

  @override
  String get release_core_workspace_registry_session_id_copied =>
      'Session ID copied.';

  @override
  String get release_core_workspace_registry_chat_details => 'Chat details';

  @override
  String get release_core_workspace_registry_server_default => 'Server default';

  @override
  String get release_core_workspace_registry_session_id => 'Session ID';

  @override
  String get release_core_workspace_registry_title => 'Title';

  @override
  String get release_core_workspace_label_terminals => 'Terminals';

  @override
  String get release_core_workspace_label_copy_id => 'Copy session ID';

  @override
  String get release_core_workspace_label_contributions => 'Contributions';

  @override
  String get release_core_workspace_owner_inactive =>
      'This workspace owner is no longer active.';

  @override
  String get release_core_workspace_select_chat => 'Select a chat first.';

  @override
  String get release_core_workspace_chat_unavailable =>
      'This chat is not available for this connection.';

  @override
  String get release_core_workspace_page_unavailable =>
      'This page is not available for this connection.';

  @override
  String release_core_client_queue_count(int count) {
    return '$count queued';
  }

  @override
  String release_core_client_queue_paused_count(int count) {
    return '$count queued — paused';
  }

  @override
  String release_core_git_diff_truncated(String diff) {
    return '$diff\n… truncated';
  }

  @override
  String get release_core_search_no_models =>
      'Hermes returned no configured selectable models.';

  @override
  String get release_core_chat_archive_unavailable =>
      'Chat archive action is unavailable.';

  @override
  String get release_core_chat_pin_unconfirmed =>
      'Pin state was not confirmed.';

  @override
  String get release_core_chat_archive_unconfirmed =>
      'Archive state was not confirmed.';

  @override
  String get release_core_chat_archive_history_unavailable =>
      'Archived history unavailable';

  @override
  String get release_core_quick_chat_history_unavailable =>
      'Quick Chat history unavailable';

  @override
  String get release_core_chat_project_ownership_unavailable =>
      'Project ownership unavailable';

  @override
  String get release_core_chat_unknown_project => 'Unknown project';

  @override
  String get release_core_chat_local_search_fallback =>
      'Message search unavailable. Showing local matches.';

  @override
  String release_core_fleet_update_eligible(String version) {
    return 'Eligible · $version';
  }

  @override
  String get release_core_fleet_update_state_1 => 'Skipped: same installation';

  @override
  String get release_core_fleet_update_state_2 => 'Not checked';

  @override
  String get release_core_fleet_update_state_3 => 'Skipped: Cloud-managed';

  @override
  String get release_core_fleet_update_state_4 =>
      'Skipped: not enrolled as a direct gateway';

  @override
  String get release_core_fleet_update_state_5 =>
      'Skipped: disconnected or busy';

  @override
  String get release_core_fleet_update_state_6 => 'No applicable update';

  @override
  String get release_core_fleet_update_state_7 =>
      'Could not verify eligibility';

  @override
  String get release_core_fleet_update_state_8 =>
      'Skipped: stale, busy or already requested';

  @override
  String get release_core_fleet_update_state_9 => 'Requesting';

  @override
  String get release_core_fleet_update_state_10 =>
      'Accepted; receipt unavailable';

  @override
  String get release_core_fleet_update_state_11 => 'Accepted; awaiting receipt';

  @override
  String get release_core_fleet_update_state_12 =>
      'Skipped: a chat on this installation is running';

  @override
  String get release_core_fleet_update_state_13 =>
      'Not confirmed; do not resend automatically';

  @override
  String get release_core_fleet_update_state_14 => 'Reconnect to check receipt';

  @override
  String get release_core_fleet_update_state_15 => 'Receipt unavailable';

  @override
  String get release_core_fleet_update_state_16 => 'Awaiting matching receipt';

  @override
  String get release_core_fleet_update_state_17 =>
      'Updated; follow-up required';

  @override
  String get release_core_fleet_update_state_19 => 'Partially updated';

  @override
  String get release_core_fleet_update_state_20 => 'Update failed';

  @override
  String get release_core_fleet_update_state_21 => 'Not confirmed';

  @override
  String get release_core_cloud_status_ready => 'Ready';

  @override
  String get release_core_cloud_status_online => 'Online';

  @override
  String get release_core_cloud_status_stopped => 'Stopped';

  @override
  String get release_core_cloud_status_error => 'Error';

  @override
  String get ng_release_more_contributions_subtitle =>
      'Reviewed reply cards for this connection';

  @override
  String get ng_release_more_gateway_fleet => 'Gateway fleet';

  @override
  String get ng_release_more_memory_graph => 'Memory graph';

  @override
  String get ng_release_more_memory_graph_subtitle =>
      'Timeline, edits and memory providers';

  @override
  String get ng_release_more_capabilities_subtitle =>
      'Install and govern skills, plugins, connectors and tool backends';

  @override
  String get ng_release_more_browser_vault => 'Browser vault';

  @override
  String get ng_release_more_browser_vault_subtitle =>
      'Site logins, addresses, cards and credential sources';

  @override
  String get ng_release_more_agent_policy => 'Agent policy';

  @override
  String get ng_release_more_agent_policy_subtitle =>
      'Approvals, checkpoints, browser access and shared metrics';

  @override
  String get ng_release_more_schedules => 'Schedules';

  @override
  String get ng_release_more_schedules_subtitle =>
      'All profiles, blueprints, catch-up and stop';

  @override
  String get ng_release_more_host_subtitle =>
      'Remote logs, health, maintenance and update';

  @override
  String get ng_release_more_providers_routes => 'Providers and routes';

  @override
  String get ng_release_more_providers_routes_subtitle =>
      'Keys, endpoints, delegation and mixtures';

  @override
  String get ng_release_more_credits_plans => 'Credits and plans';

  @override
  String get ng_release_more_credits_plans_subtitle =>
      'Consented Nous billing when the account allows it';

  @override
  String get ng_release_sign_in_or => 'or';

  @override
  String ng_release_deployment_sign_in_hint(String message) {
    return '$message You can still sign in with a deployment session token on the next step.';
  }

  @override
  String get ng_release_message_search_unavailable =>
      'Message search unavailable. Showing local matches.';

  @override
  String ng_release_insights_days(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return '$_temp0';
  }

  @override
  String get ng_release_signed_in_you => 'you';

  @override
  String get release_chat_unsent_prompt_gone =>
      'That unsent prompt is no longer in the queue.';

  @override
  String ng_release_attachment_not_attached(String name) {
    return 'The gateway did not attach $name.';
  }

  @override
  String get ng_release_gateway_not_connected =>
      'Not connected to the gateway yet.';

  @override
  String get ng_release_gateway_unreachable => 'Couldn\'t reach the gateway.';

  @override
  String get ng_release_projects_scope_changed =>
      'Projects scope is no longer selected';

  @override
  String get ng_release_missing_providers => 'Missing providers';

  @override
  String get ng_release_missing_tasks => 'Missing tasks';

  @override
  String ng_release_age_minutes(int count) {
    return '${count}m';
  }

  @override
  String ng_release_age_hours(int count) {
    return '${count}h';
  }

  @override
  String ng_release_age_days(int count) {
    return '${count}d';
  }

  @override
  String ng_release_age_weeks(int count) {
    return '${count}w';
  }

  @override
  String ng_release_age_years(int count) {
    return '${count}y';
  }

  @override
  String ng_release_compact_billions(String count) {
    return '${count}B';
  }

  @override
  String ng_release_compact_millions(String count) {
    return '${count}M';
  }

  @override
  String ng_release_compact_thousands(String count) {
    return '${count}k';
  }

  @override
  String ng_release_token_thousands(String count) {
    return '${count}K';
  }

  @override
  String ng_release_elapsed_minutes_seconds(int minutes, int seconds) {
    return '${minutes}m ${seconds}s';
  }

  @override
  String ng_release_elapsed_seconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get ng_release_notification_foreground => 'Ares was on screen';

  @override
  String get ng_release_notification_stopped => 'the turn was stopped';

  @override
  String get ng_release_more_parallel_workspace => 'Parallel workspace';

  @override
  String get ng_release_more_parallel_workspace_subtitle =>
      'Open multiple chats in tabs or side by side.';

  @override
  String get ng_release_more_cli => 'Hermes CLI';

  @override
  String get ng_release_more_cli_subtitle => 'Open a terminal and run hermes';

  @override
  String get ng_release_more_cli_insecure =>
      'Needs an HTTPS or same-device gateway connection. A plain-HTTP network gateway cannot open a host terminal.';

  @override
  String get release_chat_unknown_model => 'unknown';

  @override
  String release_chat_profile_default(String model) {
    return 'Profile default: $model';
  }

  @override
  String release_chat_profile_default_provider(String model, String provider) {
    return 'Profile default: $model • $provider';
  }

  @override
  String get release_chat_choose_provider =>
      'This model is available from multiple providers. Choose a provider to continue.';

  @override
  String get release_chat_slash_needs_gateway =>
      'Slash commands need the Desktop gateway';

  @override
  String get release_chat_recovering_without_resending =>
      'Recovering without resending';

  @override
  String get release_chat_live_request_unreachable =>
      'Sorry, I could not reach Hermes for that request.';

  @override
  String release_chat_live_working(String tool) {
    return 'Hermes is working: $tool. Not done yet.';
  }

  @override
  String get release_chat_live_finished_without_spoken_result =>
      'Hermes finished that request without a spoken result.';

  @override
  String get release_chat_reply_language_unavailable =>
      'Selected reply language is unavailable';

  @override
  String get release_chat_reply_voice_unavailable =>
      'Selected reply voice is unavailable';

  @override
  String get release_chat_reply_voice_configuration_unavailable =>
      'Reply voice configuration is unavailable';

  @override
  String get release_chat_notification_review_action =>
      'Open the chat to review the requested action.';

  @override
  String get release_chat_notification_respond => 'Open the chat to respond.';

  @override
  String get release_chat_start_new_main_window =>
      'Start a new chat in the main window.';

  @override
  String get release_chat_no_desktop_gateway => 'No Desktop gateway';

  @override
  String get release_chat_attachment_preparation_cancelled =>
      'Attachment preparation was cancelled.';

  @override
  String get release_chat_approval_authority_revoked =>
      'Approval authority was revoked.';

  @override
  String get release_chat_gateway_session_disconnected =>
      'The Desktop gateway session is no longer connected';

  @override
  String get release_chat_stop_requested =>
      'Stop requested. Waiting for Hermes to finish.';

  @override
  String release_chat_stop_request_failed(String error) {
    return 'Could not request stop: $error';
  }

  @override
  String get release_chat_queued_prompt_not_sent =>
      'The queued prompt was not sent.';

  @override
  String get release_chat_running_turn_unreachable =>
      'The running turn could not be reached. Reconnecting without resending.';

  @override
  String get release_chat_wait_for_composer =>
      'Wait for the composer to become available.';

  @override
  String get release_chat_find_in_transcript => 'Find in transcript';

  @override
  String get release_chat_open_browser_preview => 'Open browser preview';

  @override
  String get release_chat_more_tools => 'More chat tools';

  @override
  String get release_chat_queue_until_finished =>
      'Queue until this turn finishes';

  @override
  String get release_chat_format_bold => 'Bold';

  @override
  String get release_chat_format_italic => 'Italic';

  @override
  String get ng_release_chat_gateway_queue_requirements =>
      'The gateway queue needs an attached chat and a text-only prompt.';

  @override
  String get ng_release_chat_start_new_main_screen =>
      'Start a new chat from the main chat screen.';

  @override
  String get ng_release_chat_image => 'image';

  @override
  String ng_release_chat_tool_seconds(String seconds) {
    return '${seconds}s';
  }

  @override
  String get release_preview_chat_changed =>
      'Chat changed. Reconnect the preview to continue.';

  @override
  String get release_preview_authenticating_chat => 'Authenticating chat…';

  @override
  String release_preview_unavailable_reason(String reason) {
    return 'Preview unavailable: $reason';
  }

  @override
  String get release_preview_operation_failed => 'Preview operation failed.';

  @override
  String get release_preview_added_to_draft => 'Added to draft. Nothing sent.';

  @override
  String get release_preview_open_site_title => 'Open this site?';

  @override
  String release_preview_open_site_body(String origin) {
    return '$origin\n\nReader mode loads only this document. It does not share cookies, sign-in details or the page with Hermes.';
  }

  @override
  String get release_preview_open_site => 'Open site';

  @override
  String get release_preview_discard_pins_title => 'Discard unstaged pins?';

  @override
  String get release_preview_keep_pins => 'Keep pins';

  @override
  String get release_preview_share_page_title =>
      'Share this page with this chat?';

  @override
  String release_preview_share_page_body(String origin) {
    return 'Hermes can read the displayed text and element list from $origin, and scroll this pane. Navigation ends sharing. Forms and credentials are not shared.';
  }

  @override
  String get release_preview_share_page => 'Share page';

  @override
  String release_preview_comment_number(int number) {
    return 'Comment #$number';
  }

  @override
  String get release_preview_note => 'Note';

  @override
  String get release_preview_keep_pin => 'Keep pin';

  @override
  String get release_preview_title => 'Browser preview';

  @override
  String get release_preview_hide => 'Hide preview';

  @override
  String get release_preview_close_and_forget => 'Close and forget page';

  @override
  String get release_preview_site_address => 'Site address';

  @override
  String get release_preview_go_to_address => 'Go to address';

  @override
  String get release_preview_forward => 'Forward';

  @override
  String get release_preview_reload => 'Reload';

  @override
  String get release_preview_share_with_hermes => 'Share page with Hermes';

  @override
  String get release_preview_stop_sharing => 'Stop sharing page';

  @override
  String get release_preview_annotate => 'Annotate element or region';

  @override
  String get release_preview_reader_console => 'Reader console';

  @override
  String get release_preview_reconnect => 'Reconnect preview';

  @override
  String get release_preview_reader_mode_help =>
      'Reader mode: HTML and text. No scripts, embedded resources or signed-in browser profile.';

  @override
  String release_preview_sharing_origin(String origin) {
    return 'Sharing reader with this chat: $origin';
  }

  @override
  String get release_preview_annotation_help =>
      'Tap an element or drag a region to comment.';

  @override
  String get release_preview_reader_requests =>
      'Reader requests (JavaScript is off)';

  @override
  String release_preview_selected_requests(int count) {
    return '$count selected · JavaScript is off';
  }

  @override
  String get release_preview_copy_all => 'Copy all';

  @override
  String get release_preview_copy_selected => 'Copy selected';

  @override
  String get release_preview_add_log_to_draft => 'Add log to draft';

  @override
  String release_preview_requests_draft(String log) {
    return 'Reader requests:\n$log';
  }

  @override
  String release_preview_add_pins_to_draft(int count) {
    return 'Add $count to draft';
  }

  @override
  String release_preview_request_loaded(String origin, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reader elements',
      one: '$count reader element',
    );
    return 'HTTP 200 · $origin · $_temp0';
  }

  @override
  String release_preview_annotation_intro(String origin) {
    return 'Review these comments on the preview of $origin. The attached crops are numbered in the same order.';
  }

  @override
  String get release_preview_reader_region => 'reader region';

  @override
  String get release_preview_capture_failed =>
      'Could not capture these pixels.';

  @override
  String get release_preview_address_not_approved =>
      'This address is outside the approved preview origin.';

  @override
  String get release_preview_page_limit => 'Page exceeds the reader limit.';

  @override
  String get release_preview_page_unreadable => 'The page could not be read.';

  @override
  String get release_preview_page_complex =>
      'This page is too complex for reader mode.';

  @override
  String release_preview_http_failed(int statusCode) {
    return 'HTTP $statusCode. No redirect or sign-in was followed.';
  }

  @override
  String get release_preview_unsupported_type =>
      'Only HTML and plain text can open in reader mode.';

  @override
  String get release_preview_load_insecure =>
      'The site could not be loaded securely.';

  @override
  String get release_preview_crop_limit => 'Preview crop exceeds its limit.';

  @override
  String get release_preview_image_unreadable =>
      'The selected image is empty or unreadable.';

  @override
  String get release_preview_image_budget =>
      'The selected image exceeds the 64 MiB draft budget.';

  @override
  String get release_preview_image_format =>
      'Unsupported image format. Choose a JPEG, PNG, or WebP image.';

  @override
  String get release_preview_image_decode =>
      'The selected JPEG, PNG, or WebP image could not be decoded safely.';

  @override
  String get release_preview_image_sanitize =>
      'Unable to sanitize this image. Choose a valid JPEG, PNG, or WebP image.';

  @override
  String get release_preview_draft_budget =>
      'Attachments are limited to 64 MiB total per draft.';

  @override
  String get release_preview_generic_file_limit =>
      'Generic files are limited to 16 MiB each.';

  @override
  String get release_preview_image_not_sanitized =>
      'Remote images must be sanitized before upload.';

  @override
  String get release_preview_stage_failed =>
      'Could not add preview evidence to the draft. Try again.';

  @override
  String get release_misc_find_hermes_on_lan => 'Find Hermes on LAN';

  @override
  String release_misc_discovery_failed(String error) {
    return 'Discovery failed: $error';
  }

  @override
  String get release_misc_no_lan_servers =>
      'No Hermes servers found on the local network.';

  @override
  String release_misc_api_key_rejected(String endpoint, int statusCode) {
    return 'API key was rejected by $endpoint (HTTP $statusCode).';
  }

  @override
  String get release_misc_api_key_required =>
      'Server requires an API key. Enter your API_SERVER_KEY.';

  @override
  String release_misc_gateway_not_found(String endpoint) {
    return 'Gateway endpoint $endpoint returned HTTP 404. Check the Gateway path prefix and reverse-proxy routes.';
  }

  @override
  String release_misc_gateway_http_error(String endpoint, int statusCode) {
    return 'Gateway endpoint $endpoint returned HTTP $statusCode.';
  }

  @override
  String release_misc_gateway_unreachable(String endpoint) {
    return 'Cannot reach Gateway endpoint $endpoint.';
  }

  @override
  String get release_core_schedule_invalid_delivery_target =>
      'Invalid delivery target';

  @override
  String get release_core_file_save_direct_only =>
      'Only a file directly in the working directory can be saved.';

  @override
  String get release_core_file_save_hidden =>
      'Hidden files can\'t be saved by the gateway.';

  @override
  String get rel_admin_choose_provider => 'Choose a provider and a model.';

  @override
  String get rel_admin_known_effort => 'Choose a known effort level.';

  @override
  String get rel_admin_endpoint_name_required =>
      'Enter a name for this endpoint.';

  @override
  String get rel_admin_endpoint_model_required =>
      'Enter the model this endpoint serves.';

  @override
  String get rel_admin_known_api_mode => 'Choose Auto or a known API mode.';

  @override
  String get rel_admin_endpoint_id_invalid =>
      'This endpoint identifier is not usable.';

  @override
  String get rel_admin_endpoint_https =>
      'Use HTTPS for a remote endpoint, or HTTP on localhost.';

  @override
  String get rel_admin_key_invalid => 'That API key cannot be saved.';

  @override
  String get rel_admin_response_shape =>
      'The gateway response did not match the expected shape.';

  @override
  String get rel_admin_limits_required =>
      'Enter iteration, concurrency and timeout limits before saving.';

  @override
  String get rel_admin_route_required =>
      'Each route needs a name and a model before it can be saved.';

  @override
  String get rel_admin_route_unique => 'Route names must be unique.';

  @override
  String get rel_admin_route_default_invalid =>
      'The default route has to be one of the saved routes.';

  @override
  String get rel_admin_policy_required =>
      'Choose a loud or silent degraded-reference policy.';

  @override
  String get rel_admin_mixture_missing =>
      'The gateway did not return an active mixture.';

  @override
  String get rel_admin_mixture_slots_required =>
      'Name a provider and model for the aggregator and every reference.';

  @override
  String get rel_admin_chat_id_required =>
      'Enter the chat id this change applies to.';

  @override
  String rel_admin_http_error(String status) {
    return 'The gateway returned HTTP $status.';
  }

  @override
  String get rel_admin_response_unreadable =>
      'The gateway response could not be read.';

  @override
  String get rel_admin_connect_before_change =>
      'Connect the live gateway session before changing billing or a chat.';

  @override
  String get rel_admin_operation_unavailable =>
      'This gateway does not provide that operation.';

  @override
  String get rel_admin_key_required => 'Enter the key to save.';

  @override
  String get rel_admin_key_save_failed => 'The gateway did not save that key.';

  @override
  String get rel_admin_key_clear_required => 'Choose a provider key to clear.';

  @override
  String get rel_admin_key_clear_failed =>
      'The gateway did not clear that key.';

  @override
  String get rel_admin_endpoint_save_failed =>
      'The gateway did not save that endpoint.';

  @override
  String get rel_admin_endpoint_activate_failed =>
      'The gateway did not activate that endpoint.';

  @override
  String get rel_admin_accounts_secure_required =>
      'Provider accounts need an authenticated HTTPS gateway, or localhost.';

  @override
  String get rel_admin_accounts_read_failed =>
      'Provider accounts could not be read.';

  @override
  String get rel_admin_account_disconnect_failed =>
      'The gateway did not disconnect that account.';

  @override
  String get rel_admin_account_not_disconnectable =>
      'That provider account cannot be disconnected.';

  @override
  String get rel_admin_backend_required =>
      'Choose one of the available delegation backends.';

  @override
  String get rel_admin_backend_save_failed =>
      'The gateway did not select that backend.';

  @override
  String get rel_admin_routes_save_failed =>
      'The gateway did not save those routes.';

  @override
  String get rel_admin_profile_route_required =>
      'Each profile route needs a profile name.';

  @override
  String get rel_admin_profile_route_unique => 'Profile routes must be unique.';

  @override
  String get rel_admin_profile_route_default_invalid =>
      'The default profile route has to be one of the allowed profiles.';

  @override
  String get rel_admin_profile_routes_save_failed =>
      'The gateway did not save those profile routes.';

  @override
  String get rel_admin_limits_save_failed =>
      'The gateway did not save those limits.';

  @override
  String get rel_admin_mixture_save_failed =>
      'The gateway did not save that mixture.';

  @override
  String get rel_admin_credit_amount_required =>
      'Choose one of the offered credit amounts.';

  @override
  String get rel_admin_charge_check_failed =>
      'That charge could not be checked.';

  @override
  String get rel_admin_reload_amounts_missing =>
      'Auto-reload amounts were not provided, so they were not changed.';

  @override
  String get rel_admin_plan_required => 'Choose a plan first.';

  @override
  String get rel_admin_plan_scheduled_only =>
      'Only a scheduled plan change can be confirmed from here.';

  @override
  String get rel_admin_billing_refused =>
      'The gateway refused this billing request.';

  @override
  String get rel_admin_request_refused => 'The gateway refused this request.';

  @override
  String get rel_admin_endpoint_answered => 'The endpoint answered.';

  @override
  String get rel_admin_endpoint_no_answer => 'The endpoint did not answer.';

  @override
  String get rel_admin_charge_unknown =>
      'Charge outcome unknown. It may still settle. Check the portal before retrying.';

  @override
  String get rel_admin_connect_before_billing =>
      'Connect the live gateway session before reading billing. Nothing is charged from this page.';

  @override
  String get rel_admin_preset_required => 'Save a preset before applying it.';

  @override
  String get rel_admin_cancel => 'Cancel';

  @override
  String get rel_admin_refresh => 'Refresh';

  @override
  String get rel_admin_credits_and_plans => 'Credits and plans';

  @override
  String get rel_admin_saved => 'Saved';

  @override
  String get rel_admin_name => 'Name';

  @override
  String get rel_admin_base_url => 'Base URL';

  @override
  String get rel_admin_model => 'Model';

  @override
  String get rel_admin_signed_in => 'Signed in';

  @override
  String get rel_admin_not_signed_in => 'Not signed in';

  @override
  String get rel_admin_provider => 'Provider';

  @override
  String get rel_admin_apply_to_this_chat => 'Apply to this chat';

  @override
  String get rel_admin_auto => 'Auto';

  @override
  String get rel_admin_chat_completions => 'Chat Completions';

  @override
  String get rel_admin_codex_responses => 'Codex Responses';

  @override
  String get rel_admin_anthropic_messages => 'Anthropic Messages';

  @override
  String get rel_admin_could_not_complete_that_request =>
      'Could not complete that request.';

  @override
  String get rel_admin_confirm => 'Confirm';

  @override
  String get rel_admin_providers_and_billing => 'Providers and billing';

  @override
  String get rel_admin_api_keys => 'API keys';

  @override
  String get rel_admin_custom_endpoints => 'Custom endpoints';

  @override
  String get rel_admin_provider_accounts => 'Provider accounts';

  @override
  String get rel_admin_effort_and_speed_presets => 'Effort and speed presets';

  @override
  String get rel_admin_delegation => 'Delegation';

  @override
  String get rel_admin_mixture_of_agents => 'Mixture of agents';

  @override
  String get rel_admin_no_provider_keys_were_reported_for_this_profile =>
      'No provider keys were reported for this profile.';

  @override
  String get rel_admin_not_saved => 'Not saved';

  @override
  String get rel_admin_new_key_value => 'New key value';

  @override
  String get rel_admin_provider_key_saved => 'Provider key saved.';

  @override
  String get rel_admin_save_key => 'Save key';

  @override
  String get rel_admin_clear_provider_key => 'Clear provider key';

  @override
  String get rel_admin_provider_key_cleared => 'Provider key cleared.';

  @override
  String get rel_admin_clear_key => 'Clear key';

  @override
  String get rel_admin_new_endpoint => 'New endpoint';

  @override
  String get rel_admin_api_key => 'API key';

  @override
  String get rel_admin_leave_blank_to_keep_a_key_this_endpoint_already_has =>
      'Leave blank to keep a key this endpoint already has.';

  @override
  String get rel_admin_reachable => 'Reachable';

  @override
  String get rel_admin_unreachable => 'Unreachable';

  @override
  String get rel_admin_test_endpoint => 'Test endpoint';

  @override
  String get rel_admin_endpoint_saved => 'Endpoint saved.';

  @override
  String get rel_admin_save_endpoint => 'Save endpoint';

  @override
  String get rel_admin_use_this_endpoint => 'Use this endpoint';

  @override
  String
  get rel_admin_make_this_named_endpoint_the_current_model_for_this_profile =>
      'Make this named endpoint the current model for this profile?';

  @override
  String get rel_admin_endpoint_is_now_current => 'Endpoint is now current.';

  @override
  String get rel_admin_use_endpoint => 'Use endpoint';

  @override
  String get rel_admin_delete_endpoint => 'Delete endpoint';

  @override
  String get rel_admin_delete_this_named_endpoint_from_the_profile =>
      'Delete this named endpoint from the profile?';

  @override
  String get rel_admin_endpoint_deleted => 'Endpoint deleted.';

  @override
  String get rel_admin_signing_in_stays_on_the_provider_sign_in_screen =>
      'Signing in stays on the provider sign-in screen. Disconnect only runs when this gateway says the account can be removed.';

  @override
  String get rel_admin_disconnect_this_provider_account_on_the_gateway =>
      'Disconnect this provider account on the gateway?';

  @override
  String get rel_admin_provider_account_disconnected =>
      'Provider account disconnected.';

  @override
  String get rel_admin_disconnect => 'Disconnect';

  @override
  String get rel_admin_not_disconnectable => 'Not disconnectable';

  @override
  String get rel_admin_fast => 'Fast';

  @override
  String get rel_admin_preset_saved_for_this_model =>
      'Preset saved for this model.';

  @override
  String get rel_admin_save_preset => 'Save preset';

  @override
  String get rel_admin_chat_id => 'Chat id';

  @override
  String get rel_admin_apply_preset => 'Apply preset';

  @override
  String get rel_admin_set_this_chat_s_effort_and_speed_from_the_saved_preset =>
      'Set this chat\'s effort and speed from the saved preset?';

  @override
  String get rel_admin_preset_applied_to_this_chat =>
      'Preset applied to this chat.';

  @override
  String get rel_admin_this_route_sends_the_picked_effort_unchanged =>
      'This route sends the picked effort unchanged.';

  @override
  String get rel_admin_show_route_clamp => 'Show route clamp';

  @override
  String get rel_admin_delegation_backend => 'Delegation backend';

  @override
  String get rel_admin_delegation_backend_saved => 'Delegation backend saved.';

  @override
  String get rel_admin_save_backend => 'Save backend';

  @override
  String get rel_admin_max_iterations => 'Max iterations';

  @override
  String get rel_admin_max_concurrent_children => 'Max concurrent children';

  @override
  String get rel_admin_child_timeout_seconds => 'Child timeout seconds';

  @override
  String get rel_admin_delegation_effort_leave_unchanged =>
      'Delegation effort, leave unchanged';

  @override
  String get rel_admin_delegation_limits_saved => 'Delegation limits saved.';

  @override
  String get rel_admin_save_limits => 'Save limits';

  @override
  String get rel_admin_remove_route => 'Remove route';

  @override
  String get rel_admin_route_name => 'Route name';

  @override
  String get rel_admin_route_provider => 'Route provider';

  @override
  String get rel_admin_route_model => 'Route model';

  @override
  String get rel_admin_route_effort_unchanged => 'Route effort unchanged';

  @override
  String get rel_admin_add_route => 'Add route';

  @override
  String get rel_admin_default_route => 'Default route';

  @override
  String get rel_admin_delegation_routes_saved => 'Delegation routes saved.';

  @override
  String get rel_admin_save_routes => 'Save routes';

  @override
  String get rel_admin_profile_routes_saved => 'Profile routes saved.';

  @override
  String get rel_admin_save_profile_routes => 'Save profile routes';

  @override
  String get rel_admin_no_mixture_is_loaded => 'No mixture is loaded.';

  @override
  String get rel_admin_mixture_enabled => 'Mixture enabled';

  @override
  String get rel_admin_loud_degraded_references => 'Loud degraded references';

  @override
  String get rel_admin_silent_degraded_references =>
      'Silent degraded references';

  @override
  String get rel_admin_aggregator => 'Aggregator';

  @override
  String get rel_admin_aggregator_provider => 'Aggregator provider';

  @override
  String get rel_admin_aggregator_model => 'Aggregator model';

  @override
  String get rel_admin_reference_provider => 'Reference provider';

  @override
  String get rel_admin_reference_model => 'Reference model';

  @override
  String get rel_admin_add_reference_model => 'Add reference model';

  @override
  String get rel_admin_mixture_saved => 'Mixture saved.';

  @override
  String get rel_admin_save_mixture => 'Save mixture';

  @override
  String get rel_admin_credit_purchase_submitted =>
      'Credit purchase submitted.';

  @override
  String get rel_admin_credit_purchase_settled => 'Credit purchase settled.';

  @override
  String get rel_admin_credit_and_plan_changes_wait_for_confirmation_a_plan =>
      'Credit and plan changes wait for confirmation. A plan that would charge immediately is shown and not confirmed here.';

  @override
  String get rel_admin_buy_credits => 'Buy credits';

  @override
  String get rel_admin_retry_same_charge => 'Retry same charge';

  @override
  String get rel_admin_retry_the_same_credit_charge_this_does_not_start =>
      'Retry the same credit charge. This does not start a second purchase.';

  @override
  String get rel_admin_credit_purchases_are_not_available_for_this_account =>
      'Credit purchases are not available for this account.';

  @override
  String get rel_admin_auto_reload => 'Auto-reload';

  @override
  String get rel_admin_read_only_until_this_account_can_charge =>
      'Read-only until this account can charge.';

  @override
  String get rel_admin_auto_reload_updated => 'Auto-reload updated.';

  @override
  String get rel_admin_keep_going_on_credits => 'Keep going on credits';

  @override
  String get rel_admin_continue_on_credits_when_the_plan_window_is_used_up =>
      'Continue on credits when the plan window is used up?';

  @override
  String
  get rel_admin_stop_continuing_on_credits_when_the_plan_window_is_used_up =>
      'Stop continuing on credits when the plan window is used up?';

  @override
  String get rel_admin_credit_continuation_updated =>
      'Credit continuation updated.';

  @override
  String get rel_admin_this_plan_change_is_not_confirmed_from_ares =>
      'This plan change is not confirmed from Ares.';

  @override
  String get rel_admin_this_change_is_scheduled_confirm_to_apply_it =>
      'This change is scheduled. Confirm to apply it.';

  @override
  String get rel_admin_preview_plan => 'Preview plan';

  @override
  String get rel_admin_schedule_plan_change => 'Schedule plan change';

  @override
  String get rel_admin_plan_change_scheduled => 'Plan change scheduled.';

  @override
  String get rel_admin_confirm_scheduled_plan_change =>
      'Confirm scheduled plan change';

  @override
  String rel_admin_remove_key_confirm(String key) {
    return 'Remove the saved $key value from this profile?';
  }

  @override
  String rel_admin_current_endpoint(String name) {
    return '$name · current';
  }

  @override
  String rel_admin_endpoint_result(
    String status,
    String transport,
    String count,
    String message,
  ) {
    return '$status · $transport · $count models. $message';
  }

  @override
  String rel_admin_disconnect_account(String name) {
    return 'Disconnect $name';
  }

  @override
  String rel_admin_delegation_blocked(String reason) {
    return 'Delegation is blocked: $reason';
  }

  @override
  String rel_admin_backend_unavailable(String name) {
    return '$name · unavailable';
  }

  @override
  String rel_admin_reference_number(String number) {
    return 'Reference $number';
  }

  @override
  String rel_admin_reload_enable_confirm(String amount, String threshold) {
    return 'Turn on auto-reload and charge $amount when the balance falls below $threshold?';
  }

  @override
  String rel_admin_reload_disable_confirm(String amount, String threshold) {
    return 'Turn off auto-reload? It currently charges $amount when the balance falls below $threshold.';
  }

  @override
  String get rel_admin_this_plan => 'this plan';

  @override
  String rel_admin_plan_confirm(String name) {
    return 'Schedule $name. It is scheduled for the end of the current period. No charge is made now.';
  }

  @override
  String rel_admin_plan_confirm_price(String name, String price) {
    return 'Schedule $name at $price. It is scheduled for the end of the current period. No charge is made now.';
  }

  @override
  String rel_admin_plan_confirm_when(String name, String when) {
    return 'Schedule $name. It takes effect $when. No charge is made now.';
  }

  @override
  String rel_admin_plan_confirm_price_when(
    String name,
    String price,
    String when,
  ) {
    return 'Schedule $name at $price. It takes effect $when. No charge is made now.';
  }

  @override
  String rel_admin_balance(String amount) {
    return 'Balance $amount';
  }

  @override
  String rel_admin_buy_confirm(String amount) {
    return 'Charge \$$amount to the payment method on this Nous account. This spends real money.';
  }

  @override
  String rel_admin_reload_portal(String url) {
    return 'Change auto-reload on the portal: $url';
  }

  @override
  String rel_admin_team_portal(String url) {
    return 'Team subscriptions are changed on the portal: $url';
  }

  @override
  String get rel_admin_effort_none => 'none';

  @override
  String get rel_admin_effort_minimal => 'minimal';

  @override
  String get rel_admin_effort_low => 'low';

  @override
  String get rel_admin_effort_medium => 'medium';

  @override
  String get rel_admin_effort_high => 'high';

  @override
  String get rel_admin_effort_xhigh => 'xhigh';

  @override
  String get rel_admin_effort_max => 'max';

  @override
  String get rel_admin_effort_ultra => 'ultra';

  @override
  String get rel_admin_auto_lower => 'auto';

  @override
  String get rel_admin_create => 'Create';

  @override
  String get rel_admin_prompt => 'Prompt';

  @override
  String get rel_admin_new_profile_id => 'New profile ID';

  @override
  String get rel_admin_this_operation_is_unavailable_on_this_gateway =>
      'This operation is unavailable on this gateway.';

  @override
  String get rel_admin_access_denied_by_the_gateway =>
      'Access denied by the gateway.';

  @override
  String get rel_admin_connection_changed_reopen_profiles =>
      'Connection changed. Reopen Profiles.';

  @override
  String
  get rel_admin_invalid_input_or_gateway_response_check_the_target_before =>
      'Invalid input or gateway response. Check the target before retrying.';

  @override
  String get rel_admin_could_not_verify_the_result_refresh_the_target_before =>
      'Could not verify the result. Refresh the target before trying again.';

  @override
  String get rel_admin_edit_soul_md => 'Edit SOUL.md';

  @override
  String get rel_admin_persona => 'Persona';

  @override
  String get rel_admin_persona_saved => 'Persona saved.';

  @override
  String get rel_admin_not_set => 'not set';

  @override
  String get rel_admin_enabled => 'Enabled';

  @override
  String get rel_admin_keys_to_remove_comma_separated =>
      'Keys to remove (comma-separated)';

  @override
  String get rel_admin_saved_and_applied_by_the_gateway =>
      'Saved and applied by the gateway.';

  @override
  String get rel_admin_saved_a_gateway_restart_may_be_required =>
      'Saved. A gateway restart may be required.';

  @override
  String get rel_admin_create_signed_route => 'Create signed route';

  @override
  String get rel_admin_route_id => 'Route ID';

  @override
  String get rel_admin_signature => 'Signature';

  @override
  String get rel_admin_events_comma_separated => 'Events (comma-separated)';

  @override
  String get rel_admin_delivery_target => 'Delivery target';

  @override
  String get rel_admin_skills_comma_separated => 'Skills (comma-separated)';

  @override
  String get rel_admin_delivery_mode => 'Delivery mode';

  @override
  String get rel_admin_delivery_chat_id_optional =>
      'Delivery chat ID (optional)';

  @override
  String get rel_admin_hide_signing_secret => 'Hide signing secret';

  @override
  String get rel_admin_reveal_signing_secret => 'Reveal signing secret';

  @override
  String get rel_admin_edit_persona => 'Edit persona';

  @override
  String get rel_admin_portable_profile_bundle => 'Portable profile bundle';

  @override
  String get rel_admin_clone_profile => 'Clone profile';

  @override
  String get rel_admin_rename_display_label => 'Rename display label';

  @override
  String get rel_admin_rename_profile => 'Rename profile';

  @override
  String get rel_admin_new_name => 'New name';

  @override
  String get rel_admin_rename_verified => 'Rename verified.';

  @override
  String get rel_admin_delete_profile => 'Delete profile';

  @override
  String get rel_admin_profile_id_to_delete => 'Profile ID to delete';

  @override
  String get rel_admin_profile_deleted => 'Profile deleted.';

  @override
  String
  get rel_admin_profile_deleted_server_identity_cleanup_is_still_pending =>
      'Profile deleted. Server identity cleanup is still pending.';

  @override
  String get rel_admin_export_profile_archive => 'Export profile archive';

  @override
  String get rel_admin_import_profile_archive => 'Import profile archive';

  @override
  String get rel_admin_import_a_trusted_profile => 'Import a trusted profile';

  @override
  String get rel_admin_absolute_archive_path_on_gateway =>
      'Absolute archive path on gateway';

  @override
  String get rel_admin_messaging_channels => 'Messaging channels';

  @override
  String get rel_admin_dm_pairing_requests => 'DM pairing requests';

  @override
  String get rel_admin_no_pending_or_approved_users =>
      'No pending or approved users.';

  @override
  String get rel_admin_legacy_pairing_no_verifiable_request_id_ask_the_user =>
      'Legacy pairing: no verifiable request ID. Ask the user to pair again.';

  @override
  String get rel_admin_pairing_change_verified => 'Pairing change verified.';

  @override
  String get rel_admin_create_telegram_bot_by_qr => 'Create Telegram bot by QR';

  @override
  String get rel_admin_create_telegram_bot => 'Create Telegram bot';

  @override
  String get rel_admin_bot_name => 'Bot name';

  @override
  String get rel_admin_telegram_bot_creation_qr_code =>
      'Telegram bot creation QR code';

  @override
  String get rel_admin_check_telegram_pairing => 'Check Telegram pairing';

  @override
  String get rel_admin_waiting_for_telegram => 'Waiting for Telegram.';

  @override
  String get rel_admin_apply_telegram_bot => 'Apply Telegram bot';

  @override
  String get rel_admin_allowed_numeric_user_ids => 'Allowed numeric user IDs';

  @override
  String get rel_admin_saved_restart_still_required =>
      'Saved. Restart still required.';

  @override
  String get rel_admin_saved_gateway_restart_requested =>
      'Saved; gateway restart requested.';

  @override
  String get rel_admin_cancel_telegram_setup => 'Cancel Telegram setup';

  @override
  String get rel_admin_inbound_webhooks => 'Inbound webhooks';

  @override
  String get rel_admin_enable_webhook_service => 'Enable webhook service';

  @override
  String get rel_admin_enable_webhooks => 'Enable webhooks';

  @override
  String get rel_admin_enabled_restart_still_required =>
      'Enabled. Restart still required.';

  @override
  String get rel_admin_enabled_restart_requested =>
      'Enabled; restart requested.';

  @override
  String get rel_admin_route_change_verified => 'Route change verified.';

  @override
  String get rel_admin_delete_route => 'Delete route';

  @override
  String get rel_admin_disable_route => 'Disable route';

  @override
  String get rel_admin_enable_route => 'Enable route';

  @override
  String get rel_admin_back_up_entire_agent_home => 'Back up entire agent home';

  @override
  String get rel_admin_transfer_to_a_cloud_agent => 'Transfer to a Cloud agent';

  @override
  String get rel_admin_check_backup_progress => 'Check backup progress';

  @override
  String get rel_admin_save_backup_to_this_device =>
      'Save backup to this device';

  @override
  String get rel_admin_save_sensitive_full_home_archive =>
      'Save sensitive full-home archive';

  @override
  String get rel_admin_save_cancelled => 'Save cancelled.';

  @override
  String get rel_admin_backup_saved => 'Backup saved.';

  @override
  String get rel_admin_up_to_32_mib_larger_archives_remain_on_the_gateway =>
      'Up to 32 MiB. Larger archives remain on the gateway.';

  @override
  String rel_admin_persona_scope(String scope) {
    return 'Save the persona for $scope.';
  }

  @override
  String rel_admin_configure_channel(String name) {
    return 'Configure $name';
  }

  @override
  String rel_admin_channel_warning(String scope) {
    return 'Applies to $scope. Blank keeps an existing value. To remove a value, list its key below.';
  }

  @override
  String rel_admin_hook_warning(String scope) {
    return 'Applies to $scope. Use a unique name. The gateway creates a signing secret. If another operator creates the name simultaneously the host may replace that route.';
  }

  @override
  String rel_admin_hook_created(String url) {
    return 'Created $url. Store the signing secret before leaving.';
  }

  @override
  String rel_admin_clone_warning(String scope) {
    return 'Copy settings, skills, persona and potentially provider credentials from $scope. Messaging tokens are not requested.';
  }

  @override
  String rel_admin_cloned(String source, String destination) {
    return 'Cloned $source to $destination.';
  }

  @override
  String rel_admin_rename_target(String name) {
    return 'Rename $name';
  }

  @override
  String rel_admin_rename_label_warning(String scope) {
    return 'Change the presentation label for $scope. Its ID stays default.';
  }

  @override
  String rel_admin_rename_warning(String scope) {
    return 'Rename $scope on the server. A running gateway may stop.';
  }

  @override
  String rel_admin_delete_target(String name) {
    return 'Delete $name';
  }

  @override
  String rel_admin_delete_profile_warning(String scope) {
    return 'Permanently delete $scope, including sessions and credentials. Type the exact profile ID.';
  }

  @override
  String rel_admin_export_target(String name) {
    return 'Export $name';
  }

  @override
  String rel_admin_export_warning(String scope) {
    return 'Create a .tar.gz on $scope. Known credential stores are excluded, but private data can remain. Review before sharing.';
  }

  @override
  String rel_admin_archive_on(String gateway, String path) {
    return 'Archive on $gateway: $path';
  }

  @override
  String rel_admin_import_warning(String gateway) {
    return 'Use a reviewed .tar.gz already on $gateway. It can contain plugins, scripts and schedules. A new profile ID is required.';
  }

  @override
  String rel_admin_imported(String name) {
    return 'Imported $name.';
  }

  @override
  String rel_admin_approve_user(String user) {
    return 'Approve $user';
  }

  @override
  String rel_admin_revoke_user(String user) {
    return 'Revoke $user';
  }

  @override
  String rel_admin_allow_pair(String platform, String scope) {
    return '$platform on $scope: allow this user’s messaging access.';
  }

  @override
  String rel_admin_remove_pair(String platform, String scope) {
    return '$platform on $scope: remove this user’s messaging access.';
  }

  @override
  String rel_admin_telegram_start(String scope) {
    return 'Start a Telegram pairing on $scope using the gateway’s setup service.';
  }

  @override
  String rel_admin_expires(String time) {
    return 'Expires: $time';
  }

  @override
  String rel_admin_telegram_apply(String bot, String scope) {
    return 'Enable @$bot on $scope and attempt a gateway restart. Only the listed users may message it.';
  }

  @override
  String rel_admin_hooks_enable(String scope) {
    return 'Enable inbound webhooks on $scope and attempt a gateway restart.';
  }

  @override
  String rel_admin_disable_target(String name) {
    return 'Disable $name';
  }

  @override
  String rel_admin_enable_target(String name) {
    return 'Enable $name';
  }

  @override
  String rel_admin_hook_change(String name, String scope) {
    return 'Change exactly $name on $scope.';
  }

  @override
  String rel_admin_backup_warning(String gateway) {
    return 'This is not an Ares settings backup. Save all profiles, sessions and credentials on $gateway. The archive is sensitive.';
  }

  @override
  String rel_admin_backup_started(String gateway) {
    return 'Backup started on $gateway.';
  }

  @override
  String rel_admin_backup_verified(String gateway, String path) {
    return 'Backup verified on $gateway: $path';
  }

  @override
  String rel_admin_backup_running(String gateway) {
    return 'Backup still running on $gateway.';
  }

  @override
  String get rel_admin_choice_yes => 'yes';

  @override
  String get rel_admin_choice_no => 'no';

  @override
  String get rel_admin_choice_generic => 'generic';

  @override
  String get rel_admin_choice_log => 'log';

  @override
  String get rel_admin_choice_email => 'email';

  @override
  String get rel_admin_choice_github_comment => 'github_comment';

  @override
  String get rel_admin_choice_agent => 'Agent processes event';

  @override
  String get rel_admin_choice_direct => 'Direct delivery';

  @override
  String get rel_admin_configured => 'configured';

  @override
  String get rel_admin_state_pending_restart => 'pending_restart';

  @override
  String get rel_admin_state_unknown => 'unknown';

  @override
  String get rel_admin_state_connected => 'connected';

  @override
  String get rel_admin_state_disconnected => 'disconnected';

  @override
  String get rel_admin_state_disabled => 'disabled';

  @override
  String get rel_admin_state_enabled => 'enabled';

  @override
  String get rel_admin_state_running => 'running';

  @override
  String get rel_admin_state_stopped => 'stopped';

  @override
  String get rel_admin_state_error => 'error';

  @override
  String get rel_admin_state_not_configured => 'not_configured';

  @override
  String get rel_admin_state_startup_failed => 'startup_failed';

  @override
  String get rel_admin_state_gateway_stopped => 'gateway_stopped';

  @override
  String get rel_admin_state_connecting => 'connecting';

  @override
  String get rel_admin_state_retrying => 'retrying';

  @override
  String get rel_admin_state_fatal => 'fatal';

  @override
  String get rel_admin_unsupported_or_oversized_profile_archive =>
      'Unsupported or oversized profile archive.';

  @override
  String get rel_admin_current_layout => 'Current layout';

  @override
  String get rel_admin_one_pane => 'One pane';

  @override
  String get rel_admin_stacked => 'Stacked';

  @override
  String get rel_admin_side_by_side => 'Side by side';

  @override
  String get rel_admin_no_supported_appearance_in_this_profile =>
      'No supported appearance in this profile.';

  @override
  String get rel_admin_review_appearance_saved_with_this_profile =>
      'Review appearance saved with this profile';

  @override
  String get rel_admin_applies_only_to_this_named_profile_on_this_device =>
      'Applies only to this named profile on this device. An imported arrangement starts with empty panes; choose its chats yourself.';

  @override
  String get rel_admin_apply_to_this_profile_on_this_device =>
      'Apply to this profile on this device';

  @override
  String get rel_admin_export_prepares_a_tar_gz_on_the_gateway_review =>
      'Export prepares a .tar.gz on the gateway. Review its portable files before saving a copy here. Import opens a local archive for review; opening alone uploads nothing.';

  @override
  String get rel_admin_prepare_profile_export => 'Prepare profile export';

  @override
  String get rel_admin_open_tar_gz_from_this_device =>
      'Open .tar.gz from this device';

  @override
  String get rel_admin_only_selected_text_files_travel_review_for_secrets_and =>
      'Only selected text files travel. Review for secrets and private information. Config, skills and schedules can change what the new profile does.';

  @override
  String get rel_admin_include_this_reviewed_file =>
      'Include this reviewed file';

  @override
  String get rel_admin_apply_appearance_to_the_new_profile_on_this_device =>
      'Apply appearance to the new profile on this device';

  @override
  String
  get rel_admin_imports_colours_and_pane_sizes_never_chats_tools_or_session_ids =>
      'Imports colours and pane sizes, never chats, tools or session IDs.';

  @override
  String
  get rel_admin_the_gateway_retains_a_private_staged_copy_import_creates =>
      'The gateway retains a private staged copy. Import creates a new profile; it will not replace an existing one.';

  @override
  String get rel_admin_appearance_not_applied_the_gateway_did_not_confirm_the =>
      ' Appearance not applied: the gateway did not confirm the reviewed overlay.';

  @override
  String get rel_admin_appearance_applied_on_this_device =>
      ' Appearance applied on this device.';

  @override
  String get rel_admin_appearance_was_not_saved_on_this_device =>
      ' Appearance was not saved on this device.';

  @override
  String get rel_admin_save_reviewed_profile_bundle =>
      'Save reviewed profile bundle';

  @override
  String get rel_admin_profile_bundle_saved => 'Profile bundle saved.';

  @override
  String get rel_admin_import_selected_files => 'Import selected files';

  @override
  String get rel_admin_save_selected_files_to_device =>
      'Save selected files to device';

  @override
  String rel_admin_layout_first_pane(String layout, String percent) {
    return '$layout · $percent% first pane';
  }

  @override
  String rel_admin_appearance_summary(String skin, String mode, String layout) {
    return 'Skin: $skin · Mode: $mode · $layout';
  }

  @override
  String rel_admin_appearance_applied(String gateway, String profile) {
    return 'Appearance applied to $gateway / $profile.';
  }

  @override
  String rel_admin_bundle_summary(
    String profile,
    String count,
    String omitted,
  ) {
    return 'Bundle: $profile · $count reviewable files · $omitted omitted';
  }

  @override
  String rel_admin_imported_on(String name, String gateway) {
    return 'Imported $name on $gateway.';
  }

  @override
  String get rel_admin_unchanged => 'unchanged';

  @override
  String get rel_admin_mode_system => 'system';

  @override
  String get rel_admin_mode_light => 'light';

  @override
  String get rel_admin_mode_dark => 'dark';

  @override
  String get rel_admin_skin_classic => 'classic';

  @override
  String get rel_admin_skin_midnight => 'midnight';

  @override
  String get rel_admin_skin_ember => 'ember';

  @override
  String get rel_admin_skin_mono => 'mono';

  @override
  String get rel_admin_skin_cyberpunk => 'cyberpunk';

  @override
  String get rel_admin_skin_slate => 'slate';

  @override
  String get rel_admin_no_available_cloud_agents_in_this_account =>
      'No available Cloud agents in this account.';

  @override
  String get rel_admin_the_previous_undo_receipt_could_not_be_verified_no =>
      'The previous undo receipt could not be verified. No change was made.';

  @override
  String get rel_admin_transfer_to_cloud => 'Transfer to Cloud';

  @override
  String
  get rel_admin_connection_changed_leave_this_page_a_restore_already_submitted =>
      'Connection changed. Leave this page. A restore already submitted may continue.';

  @override
  String get rel_admin_find_my_cloud_agents => 'Find my Cloud agents';

  @override
  String
  get rel_admin_undo_replaces_the_destination_with_its_pre_transfer_backup =>
      'Undo replaces the destination with its pre-transfer backup.';

  @override
  String get rel_admin_replace_this_cloud_agent_with_the_entire_source_home =>
      'Replace this Cloud agent with the entire source home, including credentials, conversations and files. The source is not deleted. Incoming messaging bots are switched off.';

  @override
  String get rel_admin_type_destination_agent_id => 'Type destination agent ID';

  @override
  String
  get rel_admin_could_not_retain_the_local_undo_receipt_keep_this_page_open =>
      'Could not retain the local undo receipt. Keep this page open.';

  @override
  String get rel_admin_undo_transfer => 'Undo transfer';

  @override
  String get rel_admin_replace_cloud_agent => 'Replace Cloud agent';

  @override
  String
  get rel_admin_local_undo_receipt_forgotten_no_remote_backup_was_removed =>
      'Local undo receipt forgotten. No remote backup was removed.';

  @override
  String get rel_admin_forget_local_undo_receipt_only =>
      'Forget local undo receipt only';

  @override
  String get rel_admin_stop_before_restore => 'Stop before restore';

  @override
  String get rel_admin_do_not_close_this_page_restore_runs_on_the =>
      'Do not close this page. Restore runs on the destination and cannot be cancelled.';

  @override
  String get rel_admin_files_restored_destination_gateway_needs_attention =>
      'Files restored; destination gateway needs attention.';

  @override
  String rel_admin_transfer_sign_in(String origin) {
    return 'Sign in to exactly one saved Ares connection for $origin, then return here.';
  }

  @override
  String rel_admin_transfer_source(String gateway, String profile) {
    return 'Source: $gateway / $profile';
  }

  @override
  String rel_admin_transfer_destination(String name, String origin) {
    return 'Destination: $name · $origin / default';
  }

  @override
  String rel_admin_agent_id(String id) {
    return 'Agent ID: $id';
  }

  @override
  String rel_admin_transfer_status(String phase) {
    return 'Status: $phase';
  }

  @override
  String rel_admin_copied_percent(String percent) {
    return 'Copied $percent%';
  }

  @override
  String rel_admin_undo_point(String path) {
    return 'Undo point on destination: $path';
  }

  @override
  String rel_admin_messaging_disabled(String channels) {
    return 'Messaging disabled: $channels';
  }

  @override
  String get rel_admin_phase_prepared => 'prepared';

  @override
  String get rel_admin_phase_backup => 'backup';

  @override
  String get rel_admin_phase_upload => 'upload';

  @override
  String get rel_admin_phase_restore => 'restore';

  @override
  String get rel_admin_phase_finished => 'finished';

  @override
  String get rel_admin_phase_failed => 'failed';

  @override
  String get rel_admin_phase_undo => 'undo';

  @override
  String get rel_admin_phase_undone => 'undone';

  @override
  String rel_ops_cap_install_blocked(String verdict, String detail) {
    return 'Install blocked ($verdict): $detail';
  }

  @override
  String rel_ops_cap_scan_confirm(String verdict, String requested) {
    return 'Scan verdict: $verdict. Confirm $requested before installing.';
  }

  @override
  String rel_ops_cap_install_unconfirmed(String requested) {
    return 'The gateway has not confirmed that $requested is installed.';
  }

  @override
  String rel_ops_cap_edit_skill(String name) {
    return 'Edit $name';
  }

  @override
  String rel_ops_cap_archive_skill(String name) {
    return 'Archive $name?';
  }

  @override
  String rel_ops_cap_archive_explanation(String command) {
    return 'The skill is archived and can be restored with $command.';
  }

  @override
  String rel_ops_cap_install_anyway(String name) {
    return 'Install $name anyway';
  }

  @override
  String rel_ops_cap_install_despite_scan(String name) {
    return 'Install $name despite the scan?';
  }

  @override
  String rel_ops_cap_scan_warning(String name) {
    return 'The security scan blocked $name. This confirmation applies only to $name.';
  }

  @override
  String rel_ops_cap_accept_scan_warning(String name) {
    return 'Accepting capabilities does not override the scan of $name.';
  }

  @override
  String rel_ops_cap_review_scan(String name) {
    return 'Review scan for $name';
  }

  @override
  String rel_ops_cap_desktop_grants(String description) {
    return '$description\nFolder and preview-script grants stay in the Desktop app on that computer. Removing the plugin here does not revoke those local grants.';
  }

  @override
  String rel_ops_cap_remove_plugin(String name) {
    return 'Remove $name?';
  }

  @override
  String rel_ops_cap_probe_result(String name, String tools) {
    return 'Probe $name: $tools';
  }

  @override
  String rel_ops_cap_save_tool_grants_for(String connector) {
    return 'Save tool grants for $connector';
  }

  @override
  String rel_ops_cap_backends_for(String name) {
    return 'Backends for $name';
  }

  @override
  String rel_ops_cap_use_backend_confirmation(String name) {
    return 'Use $name?';
  }

  @override
  String rel_ops_cap_unlock_source(String name) {
    return 'Unlock $name';
  }

  @override
  String get rel_ops_cap_capabilities => 'Capabilities';

  @override
  String get rel_ops_cap_plugins => 'Plugins';

  @override
  String get rel_ops_cap_connectors => 'Connectors';

  @override
  String get rel_ops_cap_backends => 'Backends';

  @override
  String get rel_ops_cap_save_skill => 'Save skill';

  @override
  String get rel_ops_cap_archive => 'Archive';

  @override
  String get rel_ops_cap_hub_identifier => 'Hub identifier';

  @override
  String get rel_ops_cap_install => 'Install';

  @override
  String get rel_ops_cap_update_all => 'Update all';

  @override
  String get rel_ops_cap_unlock => 'Unlock';

  @override
  String get rel_ops_cap_lock => 'Lock';

  @override
  String get rel_ops_cap_this_update_adds_capabilities_nothing_changed_yet =>
      'This update adds capabilities. Nothing changed yet.';

  @override
  String get rel_ops_cap_the_scan_blocked_this_plugin =>
      'The scan blocked this plugin.';

  @override
  String get rel_ops_cap_the_plugin_was_not_changed =>
      'The plugin was not changed.';

  @override
  String get rel_ops_cap_repository => 'Repository';

  @override
  String get rel_ops_cap_install_plugin => 'Install plugin';

  @override
  String get rel_ops_cap_update_plugins => 'Update plugins';

  @override
  String get rel_ops_cap_accept_capabilities => 'Accept capabilities';

  @override
  String get rel_ops_cap_update => 'Update';

  @override
  String get rel_ops_cap_remove_desktop_half => 'Remove desktop half';

  @override
  String get rel_ops_cap_server_name => 'Server name';

  @override
  String get rel_ops_cap_command => 'Command';

  @override
  String get rel_ops_cap_http_url => 'HTTP URL';

  @override
  String get rel_ops_cap_add_server => 'Add server';

  @override
  String get rel_ops_cap_probe => 'Probe';

  @override
  String get rel_ops_cap_probe_failed => 'Probe failed.';

  @override
  String get rel_ops_cap_logs => 'Logs';

  @override
  String get rel_ops_cap_mcp_log => 'MCP log';

  @override
  String get rel_ops_cap_connector => 'Connector';

  @override
  String get rel_ops_cap_account_alias => 'Account alias';

  @override
  String get rel_ops_cap_link_account => 'Link account';

  @override
  String get rel_ops_cap_remove_account => 'Remove account';

  @override
  String get rel_ops_cap_tool_connector => 'Tool connector';

  @override
  String get rel_ops_cap_load_tools => 'Load tools';

  @override
  String get rel_ops_cap_save_tool_grants => 'Save tool grants';

  @override
  String
  get rel_ops_cap_this_policy_has_no_member_revision_so_tool_grants_stay_unchanged =>
      'This policy has no member revision, so tool grants stay unchanged.';

  @override
  String get rel_ops_cap_active => 'Active';

  @override
  String get rel_ops_cap_use => 'Use';

  @override
  String get rel_ops_cap_run_setup => 'Run setup';

  @override
  String get rel_ops_cap_terminal_backends => 'Terminal backends';

  @override
  String get rel_ops_cap_this_changes_the_terminal_backend_for_this_profile =>
      'This changes the terminal backend for this profile.';

  @override
  String get rel_ops_cap_use_backend => 'Use backend';

  @override
  String get rel_ops_cap_select => 'Select';

  @override
  String get rel_ops_cap_browser_vault => 'Browser vault';

  @override
  String
  get rel_ops_cap_saved_site_logins_addresses_and_cards_passwords_stay_in_the_secure_fields_and_are_not_listed_here =>
      'Saved site logins, addresses and cards. Passwords stay in the secure fields and are not listed here.';

  @override
  String get rel_ops_cap_remove_saved_item => 'Remove saved item';

  @override
  String get rel_ops_cap_delete_this_item => 'Delete this item?';

  @override
  String get rel_ops_cap_unlocked => 'Unlocked';

  @override
  String get rel_ops_cap_locked => 'Locked';

  @override
  String get rel_ops_cap_not_detected => 'Not detected';

  @override
  String get rel_ops_cap_master_password => 'Master password';

  @override
  String get rel_ops_cap_login => 'Login';

  @override
  String get rel_ops_cap_address => 'Address';

  @override
  String get rel_ops_cap_card => 'Card';

  @override
  String get rel_ops_cap_label => 'Label';

  @override
  String get rel_ops_cap_site_origin => 'Site origin';

  @override
  String get rel_ops_cap_identifier => 'Identifier';

  @override
  String get rel_ops_cap_password => 'Password';

  @override
  String get rel_ops_cap_authenticator_key => 'Authenticator key';

  @override
  String get rel_ops_cap_street => 'Street';

  @override
  String get rel_ops_cap_city => 'City';

  @override
  String get rel_ops_cap_postal_code => 'Postal code';

  @override
  String get rel_ops_cap_country => 'Country';

  @override
  String get rel_ops_cap_name_on_card => 'Name on card';

  @override
  String get rel_ops_cap_card_number => 'Card number';

  @override
  String get rel_ops_cap_expiry_month => 'Expiry month';

  @override
  String get rel_ops_cap_expiry_year => 'Expiry year';

  @override
  String get rel_ops_cap_security_code => 'Security code';

  @override
  String get rel_ops_cap_this_gateway_has_no_shared_metrics_consent_method =>
      'This gateway has no shared-metrics consent method.';

  @override
  String get rel_ops_cap_agent_policy => 'Agent policy';

  @override
  String get rel_ops_cap_loading_policy => 'Loading policy';

  @override
  String get rel_ops_cap_approval_timeout => 'Approval timeout';

  @override
  String get rel_ops_cap_confirm_mcp_reloads => 'Confirm MCP reloads';

  @override
  String get rel_ops_cap_command_allowlist => 'Command allowlist';

  @override
  String get rel_ops_cap_file_checkpoints => 'File checkpoints';

  @override
  String get rel_ops_cap_checkpoint_limit => 'Checkpoint limit';

  @override
  String get rel_ops_cap_browser_private_urls => 'Browser private URLs';

  @override
  String get rel_ops_cap_use_my_real_browser_profile =>
      'Use my real browser profile';

  @override
  String get rel_ops_cap_save_policy => 'Save policy';

  @override
  String get rel_ops_cap_shared_metrics_for_this_profile =>
      'Shared metrics for this profile';

  @override
  String get rel_ops_cap_send_shared_metrics => 'Send shared metrics';

  @override
  String get rel_ops_cap_error_enter_a_label => 'Enter a label.';

  @override
  String get rel_ops_cap_error_enter_a_valid_url_like_https_example_com =>
      'Enter a valid URL like https://example.com.';

  @override
  String get rel_ops_cap_error_enter_the_identifier_and_password =>
      'Enter the identifier and password.';

  @override
  String
  get rel_ops_cap_error_enter_the_card_name_number_expiry_and_security_code =>
      'Enter the card name, number, expiry and security code.';

  @override
  String get rel_ops_cap_error_enter_the_street_city_postal_code_and_country =>
      'Enter the street, city, postal code and country.';

  @override
  String
  get rel_ops_cap_error_the_gateway_returned_a_response_that_could_not_be_read =>
      'The gateway returned a response that could not be read.';

  @override
  String rel_ops_cap_error_the_gateway_refused_the_request_status(
    int statusCode,
  ) {
    return 'The gateway refused the request ($statusCode).';
  }

  @override
  String
  rel_ops_cap_error_this_connection_has_no_gateway_socket_so_method_is_unavailable(
    String method,
  ) {
    return 'This connection has no gateway socket, so $method is unavailable.';
  }

  @override
  String get rel_ops_cap_error_choose_a_skill => 'Choose a skill.';

  @override
  String get rel_ops_cap_error_the_skill_text_was_not_returned =>
      'The skill text was not returned.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_saved =>
      'The skill was not saved.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_archived =>
      'The skill was not archived.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_installed =>
      'The skill was not installed.';

  @override
  String get rel_ops_cap_error_skill_updates_did_not_start =>
      'Skill updates did not start.';

  @override
  String get rel_ops_cap_error_the_skill_was_not_removed =>
      'The skill was not removed.';

  @override
  String get rel_ops_cap_error_enter_a_skill_or_plugin_identifier =>
      'Enter a skill or plugin identifier.';

  @override
  String get rel_ops_cap_error_choose_a_plugin => 'Choose a plugin.';

  @override
  String get rel_ops_cap_error_the_plugin_was_not_removed =>
      'The plugin was not removed.';

  @override
  String get rel_ops_cap_error_the_desktop_half_was_not_removed =>
      'The desktop half was not removed.';

  @override
  String
  get rel_ops_cap_error_this_gateway_did_not_give_the_plugin_a_stable_key =>
      'This gateway did not give the plugin a stable key.';

  @override
  String get rel_ops_cap_error_the_plugin_was_not_changed =>
      'The plugin was not changed.';

  @override
  String get rel_ops_cap_error_choose_a_server => 'Choose a server.';

  @override
  String get rel_ops_cap_error_name_the_server => 'Name the server.';

  @override
  String get rel_ops_cap_error_give_the_server_a_command_or_an_http_s_url =>
      'Give the server a command or an http(s) URL.';

  @override
  String get rel_ops_cap_error_choose_a_toolset => 'Choose a toolset.';

  @override
  String get rel_ops_cap_error_tool_backend_status_was_not_returned =>
      'Tool backend status was not returned.';

  @override
  String get rel_ops_cap_error_choose_a_provider => 'Choose a provider.';

  @override
  String get rel_ops_cap_error_this_provider_has_no_setup_action =>
      'This provider has no setup action.';

  @override
  String get rel_ops_cap_error_setup_did_not_start => 'Setup did not start.';

  @override
  String get rel_ops_cap_error_choose_a_terminal_backend =>
      'Choose a terminal backend.';

  @override
  String get rel_ops_cap_error_name_the_connector => 'Name the connector.';

  @override
  String get rel_ops_cap_error_choose_an_account => 'Choose an account.';

  @override
  String
  get rel_ops_cap_error_reload_the_connector_policy_before_changing_tool_grants =>
      'Reload the connector policy before changing tool grants.';

  @override
  String get rel_ops_cap_error_choose_an_item => 'Choose an item.';

  @override
  String get rel_ops_cap_error_choose_a_source => 'Choose a source.';

  @override
  String get rel_ops_cap_error_enter_the_master_password =>
      'Enter the master password.';

  @override
  String get rel_ops_cap_error_gateway_config_was_not_returned =>
      'Gateway config was not returned.';

  @override
  String get rel_ops_cap_error_choose_a_known_approval_mode =>
      'Choose a known approval mode.';

  @override
  String get rel_ops_cap_error_use_a_positive_limit => 'Use a positive limit.';

  @override
  String get rel_ops_cap_error_the_policy_was_not_saved =>
      'The policy was not saved.';

  @override
  String get rel_ops_cap_value_manual => 'manual';

  @override
  String get rel_ops_cap_value_smart => 'smart';

  @override
  String get rel_ops_cap_value_off => 'off';

  @override
  String get rel_ops_cap_value_safe => 'safe';

  @override
  String get rel_ops_cap_value_caution => 'caution';

  @override
  String get rel_ops_cap_value_dangerous => 'dangerous';

  @override
  String get rel_ops_cap_value_blocked => 'blocked';

  @override
  String get rel_ops_cap_value_clean => 'clean';

  @override
  String get rel_ops_cap_value_ready => 'ready';

  @override
  String get rel_ops_cap_value_available => 'available';

  @override
  String get rel_ops_cap_value_unavailable => 'unavailable';

  @override
  String get rel_ops_cap_value_enabled => 'enabled';

  @override
  String get rel_ops_cap_value_disabled => 'disabled';

  @override
  String get rel_ops_cap_value_active => 'active';

  @override
  String get rel_ops_cap_value_inactive => 'inactive';

  @override
  String get rel_ops_cap_value_installed => 'installed';

  @override
  String get rel_ops_cap_value_missing => 'missing';

  @override
  String get rel_ops_cap_value_configured => 'configured';

  @override
  String get rel_ops_cap_value_not_configured => 'not_configured';

  @override
  String get rel_ops_cap_value_error => 'error';

  @override
  String get rel_ops_cap_value_unknown => 'unknown';

  @override
  String get rel_ops_cap_value_login => 'login';

  @override
  String get rel_ops_cap_value_address => 'address';

  @override
  String get rel_ops_cap_value_payment => 'payment';

  @override
  String get rel_ops_term_connecting => 'Connecting…';

  @override
  String get rel_ops_term_unbound =>
      'No matching live session or host working directory. Open the owning chat first.';

  @override
  String get rel_ops_term_unsupported =>
      'This gateway does not offer this terminal capability. No local shell was started.';

  @override
  String get rel_ops_term_local_pty_unavailable =>
      'The packaged local PTY is unavailable on this device.';

  @override
  String get rel_ops_term_operation_failed =>
      'Could not open or control the terminal. Check the host, credentials and fingerprint. No fallback shell was started.';

  @override
  String get rel_ops_term_input_refused =>
      'Input refused. Reopen the originating chat.';

  @override
  String get rel_ops_term_cancel => 'Cancel';

  @override
  String get rel_ops_term_confirm => 'Confirm';

  @override
  String get rel_ops_term_open_device_title => 'Open a shell on this device?';

  @override
  String get rel_ops_term_ssh_shell => 'SSH shell';

  @override
  String get rel_ops_term_local_shell => 'Local shell';

  @override
  String get rel_ops_term_connection_lost => 'Connection lost';

  @override
  String get rel_ops_term_shell_ended => 'Shell ended';

  @override
  String get rel_ops_term_no_owner =>
      'This chat has no authenticated gateway terminal owner. A URL or Cloud login alone does not grant a shell.';

  @override
  String get rel_ops_term_open_gateway_title => 'Open a gateway shell?';

  @override
  String get rel_ops_term_shell_expired => 'Shell ended or expired';

  @override
  String get rel_ops_term_disconnected => 'Disconnected';

  @override
  String get rel_ops_term_gateway_shell => 'Gateway shell';

  @override
  String get rel_ops_term_close_body =>
      'End this shell. To keep it running, hide the pane instead.';

  @override
  String get rel_ops_term_closing => 'Closing…';

  @override
  String get rel_ops_term_close_unconfirmed => 'Close not confirmed';

  @override
  String get rel_ops_term_processes_require_chat =>
      'Agent processes require the authenticated owning chat.';

  @override
  String get rel_ops_term_watching_processes =>
      'Watching this chat’s agent processes. Closing a mirror never stops its process.';

  @override
  String get rel_ops_term_paste_limit => 'Paste is limited to 16 KiB.';

  @override
  String get rel_ops_term_paste => 'Paste';

  @override
  String get rel_ops_term_select_first => 'Select terminal output first.';

  @override
  String get rel_ops_term_open_chat_to_insert =>
      'Open the originating chat before inserting output.';

  @override
  String get rel_ops_term_added_to_draft =>
      'Added to the originating chat draft. Nothing was sent.';

  @override
  String get rel_ops_term_close => 'Close';

  @override
  String get rel_ops_term_add_selection => 'Add selection to chat draft';

  @override
  String get rel_ops_term_new_terminal => 'New terminal';

  @override
  String get rel_ops_term_gateway_terminal => 'Gateway host terminal';

  @override
  String get rel_ops_term_verified_ssh_terminal => 'Verified SSH terminal';

  @override
  String get rel_ops_term_device_local_shell => 'This device (local shell)';

  @override
  String get rel_ops_term_local_unavailable_mobile =>
      'Local shell unavailable on mobile';

  @override
  String get rel_ops_term_watch_processes => 'Watch agent processes';

  @override
  String get rel_ops_term_select_output => 'Select or copy output';

  @override
  String get rel_ops_term_add_selected_output =>
      'Add selected output to chat draft';

  @override
  String get rel_ops_term_review_paste => 'Review clipboard paste';

  @override
  String get rel_ops_term_reconnect => 'Reconnect same shell';

  @override
  String get rel_ops_term_close_mirror => 'Close mirror';

  @override
  String get rel_ops_term_close_shell => 'Close shell';

  @override
  String get rel_ops_term_empty =>
      'Choose + to open a terminal. No shell starts automatically.';

  @override
  String rel_ops_term_open_cli_body(String host, String command) {
    return 'Start a shell on $host in the gateway\'s default folder, then run $command. This is not a device shell.';
  }

  @override
  String get rel_ops_term_cli_empty =>
      'Hermes CLI has not started. Choose + to open a terminal.';

  @override
  String get rel_ops_term_reason_stale => 'stale';

  @override
  String get rel_ops_term_reason_mismatch => 'mismatch';

  @override
  String get rel_ops_term_reason_unbound => 'unbound';

  @override
  String get rel_ops_term_reason_unsupported => 'unsupported';

  @override
  String get rel_ops_term_reason_denied => 'denied';

  @override
  String get rel_ops_term_reason_ineligible => 'ineligible';

  @override
  String get rel_ops_term_reason_unavailable => 'unavailable';

  @override
  String get rel_ops_term_reason_invalid => 'invalid';

  @override
  String get rel_ops_term_reason_insecure => 'insecure';

  @override
  String rel_ops_term_refused(String reason) {
    return 'Gateway refused this terminal operation ($reason).';
  }

  @override
  String rel_ops_term_open_device_body(String connection) {
    return 'This is the Ares device, not $connection. The shell uses your app permissions and starts in app storage.';
  }

  @override
  String rel_ops_term_open_gateway_body(String host) {
    return 'Start a shell on $host in the verified chat working directory. This is not a device shell.';
  }

  @override
  String rel_ops_term_close_tab_title(String label) {
    return 'Close $label?';
  }

  @override
  String rel_ops_term_read_only_status(String status) {
    return 'Read-only · $status';
  }

  @override
  String rel_ops_term_paste_title(String label) {
    return 'Paste into $label?';
  }

  @override
  String rel_ops_term_output_title(String label) {
    return 'Output · $label';
  }

  @override
  String rel_ops_term_mirror_status(String label) {
    return 'Read-only process mirror · $label';
  }

  @override
  String rel_ops_term_status_label(String status, String label) {
    return '$status · $label';
  }

  @override
  String rel_ops_term_ssh_tab(String user, String host, int port, int number) {
    return 'SSH $user@$host:$port · $number';
  }

  @override
  String rel_ops_term_device_tab(int number) {
    return 'This device · $number';
  }

  @override
  String rel_ops_term_gateway_tab(String host, int number) {
    return 'Gateway $host · $number';
  }

  @override
  String get rel_ops_term_earlier_output_trimmed => '[Earlier output trimmed]';

  @override
  String get rel_ops_term_ssh_dialog_title => 'Open a verified SSH terminal';

  @override
  String get rel_ops_term_ssh_dialog_body =>
      'Use a fingerprint obtained independently from the host administrator. This opens a new remote login, not the gateway or a local shell.';

  @override
  String get rel_ops_term_ssh_host => 'SSH host';

  @override
  String get rel_ops_term_ssh_port => 'Port';

  @override
  String get rel_ops_term_ssh_user => 'User';

  @override
  String get rel_ops_term_ssh_fingerprint => 'Host key fingerprint (SHA256:…)';

  @override
  String get rel_ops_term_ssh_fingerprint_optional =>
      'Host key fingerprint (optional)';

  @override
  String get rel_ops_term_ssh_fingerprint_auto_helper =>
      'Leave blank: Ares confirms the server with your gateway, or asks you once.';

  @override
  String get rel_ops_term_ssh_password => 'SSH password (not saved)';

  @override
  String get rel_ops_term_connect => 'Connect';

  @override
  String get rel_ops_ssh_invalid_destination =>
      'Invalid SSH host, port or user.';

  @override
  String get rel_ops_ssh_public_key_required =>
      'An OpenSSH Ed25519 public host key is required.';

  @override
  String get rel_ops_ssh_invalid_public_key => 'Invalid Ed25519 host key.';

  @override
  String get rel_ops_ssh_invalid_saved_key => 'Invalid saved host key.';

  @override
  String get rel_ops_ssh_enrollment_unverified =>
      'Could not verify host-key enrollment.';

  @override
  String get rel_ops_ssh_different_key_pinned =>
      'A different key is already pinned. Verify the change separately.';

  @override
  String get rel_ops_ssh_open_ssh_unavailable =>
      'System OpenSSH is unavailable.';

  @override
  String get rel_ops_ssh_confirm_host_key =>
      'Confirm the host key before connecting.';

  @override
  String get rel_ops_ssh_absolute_identity_required =>
      'Select an absolute identity file.';

  @override
  String get rel_ops_ssh_invalid_remote_port => 'Invalid remote port.';

  @override
  String get rel_ops_ssh_preview_too_large =>
      'Preview exceeds the 64 KiB limit.';

  @override
  String get rel_ops_ssh_connection_refused =>
      'SSH connection refused. Check the enrolled host key, identity and service.';

  @override
  String get rel_ops_ssh_http_not_ok =>
      'The remote service did not return HTTP 200.';

  @override
  String get rel_ops_ssh_encoded_response =>
      'Encoded responses are not supported by this preview.';

  @override
  String get rel_ops_ssh_preview_type_unsupported =>
      'Only text and HTML source can be previewed.';

  @override
  String get rel_ops_ssh_health_unconfirmed =>
      'The service did not confirm gateway health.';

  @override
  String get rel_ops_ssh_enroll_host_key_first =>
      'Enroll the host’s public key first.';

  @override
  String get rel_ops_ssh_cancel => 'Cancel';

  @override
  String get rel_ops_ssh_confirm => 'Confirm';

  @override
  String get rel_ops_ssh_pin_title => 'Pin this SSH host key?';

  @override
  String rel_ops_ssh_pin_detail(String destination, String fingerprint) {
    return '$destination\n$fingerprint\nCompare this fingerprint with the host administrator over an independent channel. No connection will be made.';
  }

  @override
  String get rel_ops_ssh_host_key_pinned => 'Host key pinned.';

  @override
  String get rel_ops_ssh_shell_detail => 'Open an interactive login shell.';

  @override
  String rel_ops_ssh_read_detail(String path, int port) {
    return 'Read $path on remote 127.0.0.1:$port through an SSH channel.';
  }

  @override
  String rel_ops_ssh_connect_title(String destination) {
    return 'Connect to $destination?';
  }

  @override
  String rel_ops_ssh_connect_detail(
    String detail,
    String fingerprint,
    String authentication,
  ) {
    return '$detail\n$fingerprint\n$authentication';
  }

  @override
  String get rel_ops_ssh_agent_auth => 'Authenticate with your SSH agent.';

  @override
  String get rel_ops_ssh_identity_auth => 'Use the selected identity file.';

  @override
  String rel_ops_ssh_gateway_responding(int port) {
    return 'Gateway is responding on remote loopback port $port.';
  }

  @override
  String get rel_ops_ssh_session_closed => 'SSH session closed.';

  @override
  String get rel_ops_ssh_session_unclean =>
      'SSH session ended without a clean exit.';

  @override
  String get rel_ops_ssh_operation_failed =>
      'SSH operation failed. Check the destination and identity.';

  @override
  String get rel_ops_ssh_title => 'Verified SSH';

  @override
  String get rel_ops_ssh_unsupported =>
      'This device has no supported system OpenSSH transport. The pinned gateway relay automatically accepts new keys and cannot be used for verified enrollment.';

  @override
  String get rel_ops_ssh_host => 'SSH host';

  @override
  String get rel_ops_ssh_port => 'SSH port';

  @override
  String get rel_ops_ssh_user => 'SSH user';

  @override
  String get rel_ops_ssh_identity =>
      'Identity file (optional; otherwise use SSH agent)';

  @override
  String get rel_ops_ssh_public_key =>
      'Public host key from administrator (ssh-ed25519)';

  @override
  String get rel_ops_ssh_review_key => 'Review host key';

  @override
  String get rel_ops_ssh_remote_port => 'Remote loopback service port';

  @override
  String get rel_ops_ssh_check_gateway => 'Check gateway over SSH';

  @override
  String get rel_ops_ssh_preview_source => 'Preview source over SSH';

  @override
  String get rel_ops_ssh_open_shell => 'Open SSH shell';

  @override
  String get rel_ops_ssh_shell_line => 'Line to remote shell';

  @override
  String get rel_ops_ssh_disconnect => 'Disconnect shell';

  @override
  String get rel_ops_host_cancel => 'Cancel';

  @override
  String get rel_ops_host_confirm => 'Confirm';

  @override
  String get rel_ops_host_title => 'Host';

  @override
  String get rel_ops_host_refresh => 'Refresh';

  @override
  String get rel_ops_host_update => 'Update remote Hermes';

  @override
  String rel_ops_host_update_confirmation(String profile) {
    return 'This starts an in-place update on the gateway host for $profile. It does not update Ares on this device. Success is the matching update receipt, not the host staying reachable.';
  }

  @override
  String get rel_ops_host_update_awaiting =>
      'Awaiting matching receipt. Update is still running.';

  @override
  String get rel_ops_host_receipt_success => 'Update receipt succeeded.';

  @override
  String get rel_ops_host_receipt_partial =>
      'Update committed, with follow-up steps still owed.';

  @override
  String get rel_ops_host_receipt_failed => 'Update receipt failed.';

  @override
  String get rel_ops_host_receipt_refused => 'Update receipt refused.';

  @override
  String get rel_ops_host_update_running => 'Update is still running.';

  @override
  String get rel_ops_host_update_unknown =>
      'Update outcome is unknown. A live gateway is not a successful update.';

  @override
  String get rel_ops_host_default_profile => 'the gateway default';

  @override
  String get rel_ops_host_restart => 'Restart remote gateway';

  @override
  String rel_ops_host_restart_shared_confirmation(String profiles) {
    return 'This restarts the gateway shared by $profiles. Live turns on this gateway are interrupted. Reconnect afterwards. Reachability is not proof the restart finished.';
  }

  @override
  String rel_ops_host_restart_confirmation(String profile) {
    return 'This restarts the remote gateway for $profile. Live turns on this gateway are interrupted. Reconnect afterwards.';
  }

  @override
  String get rel_ops_host_restart_running =>
      'Restart command is still running.';

  @override
  String get rel_ops_host_restart_finished =>
      'Restart command finished. Reconnect to the host yourself.';

  @override
  String get rel_ops_host_restart_failed => 'Restart command failed.';

  @override
  String rel_ops_host_maintenance_running(String name) {
    return '$name is still running';
  }

  @override
  String rel_ops_host_maintenance_finished(String name) {
    return '$name finished';
  }

  @override
  String rel_ops_host_maintenance_failed(String name) {
    return '$name failed';
  }

  @override
  String get rel_ops_host_curator_paused_result => 'Curator paused.';

  @override
  String get rel_ops_host_curator_resumed_result => 'Curator resumed.';

  @override
  String get rel_ops_host_reset => 'Reset remote memory files';

  @override
  String rel_ops_host_reset_confirmation(String targetName, String profile) {
    return 'Delete the $targetName memory file on $profile? This cannot be undone from Ares.';
  }

  @override
  String rel_ops_host_reset_result(String targetName, int count) {
    return 'Reset $targetName. Removed $count remote file(s).';
  }

  @override
  String get rel_ops_host_share_not_redacted =>
      'The host did not confirm the bundle was redacted. No link is shown.';

  @override
  String rel_ops_host_scope(String connection, String profile) {
    return 'These controls operate the remote gateway $connection for $profile, not this device and not the Ares client update.';
  }

  @override
  String rel_ops_host_health_running(String version, int count) {
    return 'Gateway process running $version · $count sessions';
  }

  @override
  String rel_ops_host_health_stopped(String version, int count) {
    return 'Gateway process stopped $version · $count sessions';
  }

  @override
  String rel_ops_host_heartbeat_stale(num seconds) {
    return 'Host heartbeat is stale (${seconds}s).';
  }

  @override
  String get rel_ops_host_doctor => 'Run Doctor';

  @override
  String get rel_ops_host_security_audit => 'Security audit';

  @override
  String get rel_ops_host_check_receipt => 'Check update receipt';

  @override
  String get rel_ops_host_logs => 'Remote host logs';

  @override
  String get rel_ops_host_search_logs => 'Search host logs';

  @override
  String get rel_ops_host_driver => 'Remote host driver';

  @override
  String get rel_ops_host_driver_scope =>
      'Computer Use readiness is the gateway machine\'s driver and OS permissions, not this device.';

  @override
  String rel_ops_host_computer_status(
    String platform,
    String installed,
    String ready,
  ) {
    return '$platform · installed $installed · ready $ready';
  }

  @override
  String get rel_ops_host_null => 'null';

  @override
  String get rel_ops_host_true => 'true';

  @override
  String get rel_ops_host_false => 'false';

  @override
  String get rel_ops_host_curator => 'Curator';

  @override
  String get rel_ops_host_curator_paused => 'Curator paused';

  @override
  String get rel_ops_host_curator_running => 'Curator running';

  @override
  String get rel_ops_host_no_run => 'No completed run';

  @override
  String get rel_ops_host_run_curator => 'Run Curator now';

  @override
  String get rel_ops_host_reset_memory => 'Reset memory file';

  @override
  String get rel_ops_host_reset_user => 'Reset user file';

  @override
  String get rel_ops_host_reset_both => 'Reset both files';

  @override
  String get rel_ops_host_share_consent =>
      'I agree to upload a redacted diagnostic bundle from the remote host';

  @override
  String get rel_ops_host_share => 'Share redacted diagnostics';

  @override
  String get rel_ops_host_update_unknown_installation =>
      'This installation is unknown, so the update was not sent';

  @override
  String get rel_ops_host_update_busy_installation =>
      'A chat on this installation is running';

  @override
  String get rel_ops_host_update_refused => 'Remote update refused';

  @override
  String get rel_ops_host_error_stale => 'Remote workspace: stale';

  @override
  String get rel_ops_host_error_mismatch => 'Remote workspace: mismatch';

  @override
  String get rel_ops_host_error_unbound => 'Remote workspace: unbound';

  @override
  String get rel_ops_host_error_unsupported => 'Remote workspace: unsupported';

  @override
  String get rel_ops_host_error_denied => 'Remote workspace: denied';

  @override
  String get rel_ops_host_error_ineligible => 'Remote workspace: ineligible';

  @override
  String get rel_ops_host_error_unavailable => 'Remote workspace: unavailable';

  @override
  String get rel_ops_host_error_invalid => 'Remote workspace: invalid';

  @override
  String get rel_ops_host_error_insecure => 'Remote workspace: insecure';

  @override
  String get rel_ops_host_error_request => 'Could not complete that request.';

  @override
  String get rel_svc_push_api_select_sessions =>
      'Select 1–128 durable session IDs, each 1–200 ASCII characters using only letters, digits, _ . : @ or -. Remove blank IDs and whitespace.';

  @override
  String get rel_svc_push_api_unavailable =>
      'Mobile push is unavailable on this server.';

  @override
  String get rel_svc_push_api_invalid_vapid =>
      'Invalid server VAPID public key.';

  @override
  String get rel_svc_push_api_update_plugin =>
      'This server needs an updated mobile-push plugin for automatic subscriptions.';

  @override
  String get rel_svc_push_status_android_only => 'Android only';

  @override
  String get rel_svc_push_native_prefs_sync_failed =>
      'Native notification preferences could not be synchronized.';

  @override
  String get rel_svc_push_choose_android_connection =>
      'Choose a saved connection on Android first.';

  @override
  String get rel_svc_push_status_checking_authorization =>
      'Checking server authorization';

  @override
  String get rel_svc_push_revoke_persist_failed =>
      'Could not persist revocation. Retry disabling before leaving the app.';

  @override
  String get rel_svc_push_status_off_api_ready => 'Off; server API ready';

  @override
  String get rel_svc_push_status_off_revoke_pending =>
      'Off; server revocation pending';

  @override
  String get rel_svc_push_status_off_connection_changed =>
      'Off; saved connection changed';

  @override
  String get rel_svc_push_status_pending_endpoint =>
      'Pending distributor endpoint';

  @override
  String get rel_svc_push_status_registering => 'Registering';

  @override
  String get rel_svc_push_status_pending_challenge =>
      'Pending encrypted challenge (waiting for silent server verification push)';

  @override
  String get rel_svc_push_allow_android_notifications_retry =>
      'Allow Android notifications in system settings, then retry.';

  @override
  String get rel_svc_push_plugin_invalid =>
      'The server mobile-push plugin is unavailable, outdated, or returned an invalid subscription response. Ask the operator to update it, then retry.';

  @override
  String get rel_svc_push_transport_unavailable =>
      'No push transport is available. Built-in delivery needs working Google Play Services; alternatively install a UnifiedPush distributor and retry.';

  @override
  String get rel_svc_push_transport_choice =>
      'Several UnifiedPush distributors are available. Choose one in Advanced transport, then retry.';

  @override
  String get rel_svc_push_transport_missing =>
      'The selected UnifiedPush distributor is unavailable. Restore it or choose another in Advanced transport.';

  @override
  String get rel_svc_push_companion_unavailable =>
      'The server mobile-push companion is unavailable. It may be missing or disabled, or this connection may point to the wrong dashboard. Install or enable the companion on the server, check the dashboard connection, then refresh. See Server setup guide above.';

  @override
  String get rel_svc_push_server_denied =>
      'Server denied mobile push. Ask the operator to authorize this principal and these sessions.';

  @override
  String get rel_svc_push_not_ready =>
      'Mobile push is not ready. Check server plugin authorization, distributor and network, then retry.';

  @override
  String get rel_svc_push_availability_read_failed =>
      'Unable to read Android push availability. Retry below.';

  @override
  String get rel_svc_push_setup_failed =>
      'Push setup failed. Check Android permission, server authorization and transport, then retry.';

  @override
  String rel_svc_push_status(String status) {
    return 'Status: $status';
  }

  @override
  String rel_svc_push_status_bound(
    String bound,
    String connection,
    String status,
  ) {
    return 'Status: Bound to $bound (not active for $connection; handshake: $status)';
  }

  @override
  String get rel_svc_push_another_saved_connection =>
      'another saved connection';

  @override
  String get rel_svc_push_background_notifications =>
      'Background notifications';

  @override
  String rel_svc_push_bound_subtitle(String bound, String connection) {
    return 'Bound to $bound — revoke that binding below before enabling for $connection';
  }

  @override
  String rel_svc_push_private_activity(String connection) {
    return 'Private server activity for $connection';
  }

  @override
  String rel_svc_push_bound_warning_named(String bound) {
    return 'Bound to another saved connection ($bound). Disable and revoke that binding before enabling for this connection.';
  }

  @override
  String get rel_svc_push_bound_warning =>
      'Bound to another saved connection. Disable and revoke that binding before enabling for this connection.';

  @override
  String get rel_svc_push_local_notifications_muted =>
      'Local notifications are turned off above. Background notification consent is unchanged, but ordinary background activity hints are muted until \"Enable notifications\" is turned on.';

  @override
  String rel_svc_push_legacy_subscription(int count) {
    return 'Legacy subscription: $count selected session(s) only. It will not expand automatically. Turn off, then on to opt in to server-authorized sessions.';
  }

  @override
  String get rel_svc_push_authorized_binding =>
      'Bound only to this saved connection and profile. Session access follows current server authorization.';

  @override
  String get rel_svc_push_revocation_pending =>
      'Server revocation pending. Local delivery is off; retry while the original saved login is available.';

  @override
  String get rel_svc_push_refresh_retry => 'Refresh / retry';

  @override
  String rel_svc_push_disable_named(String bound) {
    return 'Disable and revoke $bound';
  }

  @override
  String get rel_svc_push_other_connection => 'other connection';

  @override
  String get rel_svc_push_disable => 'Disable and revoke';

  @override
  String get rel_svc_push_refresh_explanation =>
      'Refresh / retry rechecks availability after server setup; it cannot install the companion. Enabling notifications remains a separate choice.';

  @override
  String get rel_svc_push_companion_required =>
      'Background notifications require a separately installed and enabled server-side mobile-push companion. Android cannot install it. Updating the APK alone does not set up the server.';

  @override
  String get rel_svc_push_server_setup_guide => 'Server setup guide';

  @override
  String get rel_svc_push_enable_disclosure =>
      'Enable to request Android notification permission and share this installation’s endpoint and encryption keys with this server. Encrypted activity hints contain no chat content. Only sessions authorized by your server login are included.';

  @override
  String get rel_svc_push_transport_disclosure =>
      'Built-in delivery uses Google’s push transport and needs Google Play Services, but includes no Firebase SDK. An optional UnifiedPush distributor can be used instead. Delivery is best-effort; reopen Hermes to reconcile.';

  @override
  String get rel_svc_push_advanced_transport => 'Advanced transport';

  @override
  String get rel_svc_push_automatic_explanation =>
      'Automatic preserves an existing distributor choice, otherwise uses built-in Google delivery when available. Disable before changing transport.';

  @override
  String get rel_svc_push_transport_label => 'Push transport';

  @override
  String get rel_svc_push_automatic_recommended => 'Automatic (recommended)';

  @override
  String get rel_svc_push_selected_unavailable =>
      'Selected distributor (unavailable)';

  @override
  String get rel_svc_push_no_transport_detected =>
      'No available transport detected. Built-in delivery needs Google Play Services; without it, install and configure a UnifiedPush distributor, then refresh.';

  @override
  String get rel_svc_push_channel_turns_name => 'Ares Turns';

  @override
  String get rel_svc_push_channel_turns_description =>
      'Notifications for completed background turns';

  @override
  String get rel_svc_push_channel_attention_name => 'Ares Attention';

  @override
  String get rel_svc_push_channel_attention_description =>
      'Approvals and input requests that need you';

  @override
  String get rel_svc_push_channel_background_name => 'Ares Background';

  @override
  String get rel_svc_push_channel_background_description =>
      'Background task completions';

  @override
  String get rel_svc_push_channel_notices_name => 'Ares Notices';

  @override
  String get rel_svc_push_channel_notices_description =>
      'Credit and plugin notices';

  @override
  String get rel_svc_push_diag_not_initialised => 'not initialised';

  @override
  String get rel_svc_push_diag_replies_off => 'replies are off';

  @override
  String get rel_svc_push_diag_conversation => 'conversation';

  @override
  String get rel_svc_push_diag_conversation_permission_denied =>
      'conversation; permission denied';

  @override
  String rel_svc_push_diag_conversation_error(String error) {
    return 'conversation: $error';
  }

  @override
  String get rel_svc_push_diag_failures_off => 'failures are off';

  @override
  String rel_svc_push_diag_kind_off(String kind) {
    return '$kind is off';
  }

  @override
  String get rel_svc_push_diag_windows_setting_unknown =>
      'Windows did not report its notification setting';

  @override
  String get rel_svc_backup_not_hermes_configuration_backup =>
      'This file is not a Hermes configuration backup.';

  @override
  String get rel_svc_backup_newer_version_cannot_import =>
      'This backup was made by a newer version of the app and cannot be imported.';

  @override
  String get rel_svc_backup_missing_client_certificate =>
      'This backup claims a client certificate for a connection but does not contain it, so a complete restore is not possible.';

  @override
  String get rel_svc_backup_damaged_unreadable =>
      'This backup file is damaged and could not be read.';

  @override
  String get rel_svc_backup_unsupported_preference_type =>
      'A saved preference has an unsupported type and cannot be exported.';

  @override
  String get rel_svc_backup_choose_passphrase_api_keys =>
      'Choose a passphrase — the backup contains your API keys.';

  @override
  String get rel_svc_backup_could_not_protect_safely =>
      'The backup could not be protected safely.';

  @override
  String get rel_svc_backup_unsupported_encryption =>
      'This backup uses an unsupported encryption scheme.';

  @override
  String get rel_svc_backup_wrong_passphrase_or_altered =>
      'Wrong passphrase, or this backup file has been altered.';

  @override
  String get rel_svc_backup_share_subject => 'Hermes configuration backup';

  @override
  String get rel_svc_backup_selected_file_unreadable =>
      'That file could not be read.';

  @override
  String rel_svc_backup_connections_added(int count) {
    return '$count added';
  }

  @override
  String rel_svc_backup_connections_updated(int count) {
    return '$count updated';
  }

  @override
  String rel_svc_backup_connections_removed(int count) {
    return '$count removed';
  }

  @override
  String get rel_svc_backup_no_connection_changes => 'No connection changes';

  @override
  String rel_svc_backup_connections_summary(String changes) {
    return 'Connections: $changes';
  }

  @override
  String rel_svc_backup_restore_summary(String connections, int count) {
    return '$connections · $count settings restored';
  }

  @override
  String rel_svc_backup_certificate_not_included(String label, String error) {
    return 'The client certificate for \"$label\" could not be included in this backup: $error';
  }

  @override
  String get rel_svc_backup_certificate_password_needed =>
      'This certificate needs its password. Enter it below and it will open automatically.';

  @override
  String get rel_svc_backup_certificate_password_or_corrupt =>
      'The certificate password is incorrect, or the file is corrupted.';

  @override
  String get rel_svc_backup_certificate_password_incorrect =>
      'The certificate password is incorrect.';

  @override
  String get rel_svc_backup_certificate_unsupported_encryption =>
      'This certificate uses an encryption method the app cannot read.';

  @override
  String get rel_svc_backup_certificate_unreadable_pkcs12 =>
      'The selected file is not a readable PKCS#12 (.p12/.pfx) certificate.';

  @override
  String get rel_svc_backup_certificate_unreadable =>
      'The selected certificate could not be read.';

  @override
  String get rel_svc_backup_not_certificate_file =>
      'That file is not a certificate: pick a .p12/.pfx container or PEM certificate and key files.';

  @override
  String get rel_svc_backup_not_pem_certificate =>
      'The selected certificate is not a PEM certificate.';

  @override
  String get rel_svc_backup_not_pem_private_key =>
      'The selected private key is not a PEM private key.';

  @override
  String get rel_svc_backup_certificate_pair_unloadable =>
      'The selected certificate and private key could not be loaded.';

  @override
  String get rel_svc_backup_saved_certificate_files_unreadable =>
      'The saved client certificate files could not be read.';

  @override
  String get rel_svc_backup_client_certificate_storage_failed =>
      'The client certificate could not be stored securely on this device.';

  @override
  String get rel_svc_backup_certificate_storage_failed =>
      'The certificate could not be stored securely on this device.';

  @override
  String get rel_svc_backup_client_certificate_label => 'Client certificate';

  @override
  String rel_svc_backup_search_dashboard_unreachable(String error) {
    return 'Could not reach the dashboard: $error';
  }

  @override
  String get rel_svc_backup_search_credentials_rejected =>
      'The dashboard rejected the saved credentials. Check the dashboard username and password for this connection.';

  @override
  String get rel_svc_backup_search_not_supported =>
      'This dashboard does not expose session search. Update Hermes on the host, or switch back to on-device search.';

  @override
  String rel_svc_backup_search_redirected(int statusCode) {
    return 'The dashboard redirected session search (HTTP $statusCode). Ares does not follow redirects with saved credentials; check the connection address.';
  }

  @override
  String rel_svc_backup_search_http_failed(int statusCode) {
    return 'Session search failed with HTTP $statusCode.';
  }

  @override
  String get rel_svc_backup_search_malformed_response =>
      'The dashboard returned a malformed search response.';

  @override
  String get rel_svc_backup_search_unexpected_response =>
      'The dashboard returned an unexpected search response.';

  @override
  String get rel_svc_backup_search_too_many_results =>
      'The dashboard returned more search results than requested.';

  @override
  String get rel_svc_backup_message_search_unexpected_response =>
      'Unexpected message search response.';

  @override
  String get rel_svc_backup_message_search_unexpected_result =>
      'Unexpected message search result.';

  @override
  String get rel_svc_backup_ai_search_api_key_rejected =>
      'The Hermes API rejected the saved API key.';

  @override
  String rel_svc_backup_ai_search_http_failed(int statusCode) {
    return 'AI query rewrite failed with HTTP $statusCode.';
  }

  @override
  String get rel_svc_backup_ai_search_no_usable_query =>
      'The selected model returned no usable search query.';

  @override
  String get rel_svc_backup_ai_search_malformed_response =>
      'Hermes returned a malformed AI rewrite response.';

  @override
  String get rel_svc_backup_space_name_already_exists =>
      'A space with this name already exists';

  @override
  String get rel_svc_backup_space_name_length_invalid =>
      'Space name must be 1–80 characters';

  @override
  String get ng_rel_svc_backup_gateway_address_required =>
      'Enter the address of your Hermes dashboard.';

  @override
  String ng_rel_svc_backup_gateway_address_scheme(String scheme) {
    return 'The address must start with http:// or https:// (got $scheme).';
  }

  @override
  String get ng_rel_svc_backup_gateway_address_invalid =>
      'That address is not valid.';

  @override
  String get ng_rel_svc_backup_gateway_address_no_host =>
      'The address has no host name.';

  @override
  String get ng_rel_svc_backup_sign_in_main_window =>
      'Sign in in the main window.';

  @override
  String get rel_svc_backup_sign_in_renewal_failed =>
      'The gateway couldn\'t renew the sign-in right now.';

  @override
  String get rel_svc_backup_sign_in_provider_unreachable =>
      'The gateway couldn\'t renew the sign-in: its sign-in provider is unreachable.';

  @override
  String get rel_svc_backup_sign_in_renewal_timed_out =>
      'Timed out renewing the sign-in.';

  @override
  String get rel_svc_backup_sign_in_no_tokens =>
      'The gateway returned no sign-in tokens.';

  @override
  String get ng_rel_svc_backup_probe_timed_out =>
      'Timed out. Check the address, VPN or Tailscale connection.';

  @override
  String ng_rel_svc_backup_probe_tls_failed(String error) {
    return 'TLS handshake failed: $error';
  }

  @override
  String ng_rel_svc_backup_gateway_answered_http(int statusCode) {
    return 'The gateway answered HTTP $statusCode.';
  }

  @override
  String get ng_rel_svc_backup_gateway_answer_timed_out =>
      'The gateway took too long to answer.';

  @override
  String ng_rel_svc_backup_browser_callback_not_ready(String error) {
    return 'Couldn\'t get ready for the browser to come back: $error';
  }

  @override
  String get ng_rel_svc_backup_browser_signed_in_body =>
      'You can go back to Hermes now.';

  @override
  String get ng_rel_svc_backup_browser_waiting_title => 'Waiting for sign-in';

  @override
  String get ng_rel_svc_backup_browser_not_current =>
      'This page is not part of the current sign-in.';

  @override
  String get ng_rel_svc_backup_browser_open_failed =>
      'Couldn\'t open the browser to sign in.';

  @override
  String get ng_rel_svc_backup_browser_sign_in_timed_out =>
      'The sign-in took too long. Try again.';

  @override
  String ng_rel_svc_backup_gateway_refused_sign_in(int statusCode) {
    return 'The gateway refused the sign-in (HTTP $statusCode).';
  }

  @override
  String get rel_svc_misc_alert_caution => 'Caution';

  @override
  String get rel_svc_misc_alert_important => 'Important';

  @override
  String get rel_svc_misc_alert_tip => 'Tip';

  @override
  String get rel_svc_misc_alert_warning => 'Warning';

  @override
  String get rel_svc_misc_allow_folder_session =>
      'Allow this folder until the session ends.';

  @override
  String get rel_svc_misc_allow_website_session =>
      'Allow this website until the session ends.';

  @override
  String rel_svc_misc_approval_needed_title(String title) {
    return 'Approval needed — $title';
  }

  @override
  String get rel_svc_misc_attach_file_reference => 'Attach a file reference';

  @override
  String get rel_svc_misc_attach_folder_reference =>
      'Attach a folder reference';

  @override
  String get rel_svc_misc_attach_git_context => 'Attach git context';

  @override
  String get rel_svc_misc_attach_image_reference => 'Attach an image reference';

  @override
  String get rel_svc_misc_attach_staged_diff => 'Attach the staged diff';

  @override
  String get rel_svc_misc_attach_tool_reference => 'Attach a tool reference';

  @override
  String get rel_svc_misc_attach_unstaged_diff => 'Attach the unstaged diff';

  @override
  String get rel_svc_misc_attach_url_reference => 'Attach a URL reference';

  @override
  String get rel_svc_misc_background_task_completed =>
      'Background task completed';

  @override
  String rel_svc_misc_background_task_named_completed(String taskId) {
    return 'Background task $taskId completed';
  }

  @override
  String get rel_svc_misc_chat => 'Chat';

  @override
  String get rel_svc_misc_compacting_context =>
      'Compacting conversation context…';

  @override
  String rel_svc_misc_completed_in(String duration) {
    return 'Completed in $duration';
  }

  @override
  String get rel_svc_misc_context_compacted => 'Conversation context compacted';

  @override
  String get rel_svc_misc_cron_readback_mismatch =>
      'Cron model read-back did not match';

  @override
  String get rel_svc_misc_cron_update_rejected => 'Cron update rejected';

  @override
  String get rel_svc_misc_deny_folder_grant => 'Do not grant this folder.';

  @override
  String get rel_svc_misc_deny_website_grant => 'Do not grant this website.';

  @override
  String rel_svc_misc_failed_after(String duration) {
    return 'Failed after $duration';
  }

  @override
  String get rel_svc_misc_gateway_folder_unnamed =>
      'The gateway did not name a folder.';

  @override
  String get rel_svc_misc_gateway_idle_unconfirmed =>
      'The gateway is idle. The previous turn’s outcome could not be confirmed.';

  @override
  String get rel_svc_misc_gateway_turn_failed => 'Gateway turn failed';

  @override
  String rel_svc_misc_gateway_turn_status(String status) {
    return 'Gateway turn $status';
  }

  @override
  String get rel_svc_misc_gateway_website_unnamed =>
      'The gateway did not name a website.';

  @override
  String get rel_svc_misc_hermes_review => 'Hermes review';

  @override
  String get rel_svc_misc_hermes_turn_failed => 'Hermes turn failed';

  @override
  String get rel_svc_misc_image_recovery_companion_gap =>
      'Image and text recovery is not available on companion recovery. An unacknowledged image send cannot be restored on this connection, and nothing is sent again automatically.';

  @override
  String get rel_svc_misc_image_recovery_rest_gap =>
      'Image and text recovery is not available on Classic REST/SSE. An unacknowledged image send cannot be restored on this connection, and nothing is sent again automatically.';

  @override
  String rel_svc_misc_input_needed_title(String title) {
    return 'Input needed — $title';
  }

  @override
  String get rel_svc_misc_parallel_workspace_connection_changed =>
      'The connection changed. Reopen it to use the workspace.';

  @override
  String get rel_svc_misc_preparing => 'Preparing';

  @override
  String get rel_svc_misc_save_folder_grant =>
      'Save this folder grant for later requests.';

  @override
  String get rel_svc_misc_save_website_grant =>
      'Save this website grant for later requests.';

  @override
  String get rel_svc_misc_stored_identity_turn_conflict =>
      'This chat was opened through its stored identity while another turn was admitted. The unsent prompt was not sent; retry explicitly after that turn finishes.';

  @override
  String get rel_svc_misc_untitled => 'Untitled';

  @override
  String get rel_svc_misc_wake_capture_silent =>
      'Client wake capture hears only silence — check OS microphone access and re-toggle wake word.';

  @override
  String get rel_svc_misc_wake_capture_stalled =>
      'Client wake capture stalled: no microphone audio callbacks arrived.';

  @override
  String rel_svc_misc_wake_feed_refused(int count, String detail) {
    return 'Wake-word feed refused $count consecutive frames$detail — re-toggle wake word to re-arm.';
  }

  @override
  String rel_svc_misc_wake_microphone_failed(String error) {
    return 'Client wake microphone stream failed: $error';
  }

  @override
  String get rel_svc_misc_wake_track_ended =>
      'Microphone track ended during wake-word capture — re-toggle wake word to re-arm.';

  @override
  String get rel_svc_misc_website => 'Website';

  @override
  String get rel_svc_lan_timeout => 'LAN discovery timed out';

  @override
  String get rel_svc_notification_permission_denied => 'permission denied';

  @override
  String get rel_svc_notifications_off => 'notifications are off';

  @override
  String rel_chat_preview_pin_label(int number, String note) {
    return '#$number $note';
  }

  @override
  String rel_chat_preview_pin_number(int number) {
    return '#$number';
  }

  @override
  String ng_rel_chat_wake_status_notice(String status, String notice) {
    return '$status — $notice';
  }

  @override
  String ng_rel_chat_cost_amount(String amount) {
    return '\$$amount';
  }

  @override
  String ng_rel_chat_context_ratio(String used, String maximum) {
    return '$used / $maximum';
  }

  @override
  String ng_rel_chat_connection_reason(String status, String reason) {
    return '$status $reason';
  }

  @override
  String ng_rel_chat_notice_time(String message, String time) {
    return '$message · $time';
  }

  @override
  String ng_rel_chat_attachment_progress(String name, String progress) {
    return '$name · $progress';
  }

  @override
  String ng_rel_chat_tool_detail(String name, String detail) {
    return '$name · $detail';
  }

  @override
  String get fleet_managed_ssh_title => 'Gateway-managed SSH';

  @override
  String get fleet_managed_ssh_intro =>
      'Manage SSH hosts already saved on this gateway, from any device. Hermes must already be installed on the remote host. This starts or attaches an owned remote service, not an Ares chat connection. Managed updates and recovery are available only in native Desktop.';

  @override
  String get fleet_managed_ssh_read => 'Read saved SSH hosts';

  @override
  String get fleet_managed_ssh_trust =>
      'On this first connection, the gateway will trust and remember this host’s SSH key. A later key change will be flagged and blocked. The gateway does not report the key fingerprint, so Ares cannot display or store it. Only continue if you trust this first connection.';

  @override
  String get fleet_managed_ssh_changed =>
      'This host’s SSH key changed. Connection blocked. Someone with access to the gateway host must independently verify the new key fingerprint and remove the old trusted key there. Retry only after that verification and repair. Ares does not replace the trusted key.';

  @override
  String get fleet_managed_ssh_disconnect_warning =>
      'Disconnect the SSH tunnel and stop the remote service owned by this gateway? This can interrupt other clients using that service.';

  @override
  String get fleet_managed_ssh_verify => 'Verify the key yourself instead';

  @override
  String fleet_managed_ssh_pending(int seconds) {
    return 'Waiting for the gateway: $seconds s. Leaving this page does not cancel bootstrap. If the request fails, check status before retrying.';
  }

  @override
  String fleet_managed_ssh_status(
    String host,
    int localPort,
    int remotePort,
    String version,
    String reused,
  ) {
    return 'Host: $host\nGateway loopback port: $localPort\nRemote loopback port: $remotePort\nHermes: $version\nReused: $reused';
  }

  @override
  String get fleet_managed_ssh_disconnect => 'Disconnect';

  @override
  String get ng_slash_suggestions_loading => 'Loading commands…';

  @override
  String get ng_slash_suggestions_empty => 'No matching commands';

  @override
  String get ng_slash_suggestions_label => 'Command suggestions';

  @override
  String get ng_slash_suggestions_skill => 'Skill';

  @override
  String get settings_classic_title => 'Classic Settings';

  @override
  String get settings_nextgen_title => 'NextGen Settings';

  @override
  String get settings_category_general => 'General & language';

  @override
  String get settings_category_chat => 'Chat & sessions';

  @override
  String get settings_category_device => 'Device & shortcuts';

  @override
  String get settings_category_connections => 'Connections & models';

  @override
  String get settings_category_security => 'Privacy & backup';

  @override
  String get settings_category_about => 'About & help';

  @override
  String get settings_reopen_chat =>
      'Restore last chat when returning to a gateway';

  @override
  String get settings_reopen_chat_hint =>
      'Cold starts open the welcome screen. Links and notifications open the requested chat.';

  @override
  String get settings_danger => 'Danger zone';

  @override
  String browser_vault_lock_source(String name) {
    return 'Lock $name?';
  }

  @override
  String get release_core_fleet_update_state_refused => 'Update refused';

  @override
  String get git_review_discard_listed_title => 'Discard the listed changes?';

  @override
  String get git_review_discard_listed_body =>
      'Only the files listed here are discarded: tracked files return to HEAD and listed untracked files are removed. Files that appear after this list was loaded are kept.';

  @override
  String get git_review_scope_changed =>
      'The changed files no longer match the list you reviewed. The list has been refreshed; review it and try again.';

  @override
  String get git_review_scope_folder =>
      'This list includes a whole untracked folder whose files are not listed one by one. Stage or discard that folder on its own first.';

  @override
  String get git_review_scope_incomplete =>
      'Some changed files could not be shown, so actions on the whole list are unavailable. Act on files one at a time.';

  @override
  String get release_chat_queued_prompt_delivery_uncertain =>
      'The connection dropped while a queued prompt was being sent. Ares is checking whether Hermes received it and will not send it again until that is known.';

  @override
  String get release_core_client_held_queue_bar_delivery_uncertain =>
      'Checking whether this prompt was received';

  @override
  String get release_chat_queued_prompt_resend_uncertain =>
      'This prompt may already have reached Hermes. Sending it again could run it twice.';

  @override
  String get release_chat_queued_prompt_send_again => 'Send again';

  @override
  String get model_picker_settings_title => 'Model picker';

  @override
  String get model_picker_settings_subtitle =>
      'Choose which providers and models the model pickers show';

  @override
  String get model_picker_automatic => 'Automatic';

  @override
  String get model_picker_show => 'Show';

  @override
  String get model_picker_hide => 'Hide';

  @override
  String get model_picker_explain_confirmed =>
      'Automatic shows the providers this gateway reports as configured for this profile.';

  @override
  String get model_picker_explain_unconfirmed =>
      'This server doesn\'t confirm which providers you configured, so Automatic shows only custom, local and current providers. Choose Show for any other provider you use.';

  @override
  String get model_picker_pinned_note =>
      'The model a chat is using always stays in its picker.';

  @override
  String get model_picker_hint_configured => 'Configured';

  @override
  String get model_picker_hint_custom => 'Custom endpoint';

  @override
  String get model_picker_hint_current => 'Current provider';

  @override
  String get model_picker_hint_local => 'Local models';

  @override
  String get model_picker_hint_routing => 'Routing mode';

  @override
  String get model_picker_hint_unconfirmed =>
      'Credentials found, not confirmed as configured';

  @override
  String get model_picker_hint_not_signed_in => 'Not signed in';

  @override
  String model_picker_model_count(int count) {
    return 'Models: $count';
  }

  @override
  String get model_picker_auto_shown => 'Automatic: shown';

  @override
  String get model_picker_auto_hidden => 'Automatic: hidden';

  @override
  String get model_picker_choose_models => 'Choose models';

  @override
  String model_picker_hidden_count(int count) {
    return 'Hidden: $count';
  }

  @override
  String get model_picker_provider_hidden_note =>
      'This provider is hidden, so none of its models appear in the pickers.';

  @override
  String get model_picker_missing_title => 'No longer reported by this gateway';

  @override
  String get model_picker_forget => 'Forget';

  @override
  String get model_picker_reset => 'Reset all to Automatic';

  @override
  String model_picker_load_failed(Object error) {
    return 'Couldn\'t load providers: $error';
  }

  @override
  String get model_picker_save_failed =>
      'Couldn\'t save model picker settings.';

  @override
  String get model_picker_no_providers =>
      'This gateway didn\'t report any providers.';

  @override
  String get model_picker_all_hidden =>
      'Every model is hidden by your Model picker settings.';

  @override
  String get notification_connection_missing =>
      'This notification belongs to a connection that is no longer saved on this device.';

  @override
  String get whats_new_title => 'What\'s new in Ares';

  @override
  String get whats_new_dismiss => 'Got it';

  @override
  String get whats_new_501_sidebar =>
      'Swiping back from the left edge now opens the sidebar and keeps it open.';

  @override
  String get whats_new_501_popup =>
      'After each update, Ares now shows you what changed.';

  @override
  String get whats_new_520_picker =>
      'The model picker wheel has a new look: raised keys that slide into the screen, five models at a time, and a search for any model.';

  @override
  String get whats_new_520_widgets =>
      'Widgets in replies now run live in the chat instead of showing as plain text.';

  @override
  String get whats_new_520_widgets_browser =>
      'Widgets in replies can now be opened, running, in your browser.';

  @override
  String get whats_new_520_context =>
      'The context meter is now a thicker bar with a moving starfield, with the word Context and the percentage inside it.';

  @override
  String get whats_new_520_local_hermes =>
      'Ares can now install and run Hermes on this computer, with local models. Find it under Run Hermes on this computer when you add a connection, or in Settings.';

  @override
  String get whats_new_520_install_game =>
      'Installs and model downloads show how far along they are, and there is a small skateboard game to play while you wait.';

  @override
  String get whats_new_520_agents =>
      'Agents has a new home in the sidebar. Each agent wears the medallion of a Greek god, which you pick when you create it or from Change avatar, and a tap opens its chat.';

  @override
  String get whats_new_520_skate =>
      'Skate, a one-button skateboard game, is under More.';

  @override
  String get whats_new_521_agents_status =>
      'Agent avatars now show what each agent is doing: a green glow while it works, yellow while it waits for you, and red when its last turn failed. An agent\'s chat shows its avatar, name and status at the top.';

  @override
  String get whats_new_521_agents_setup =>
      'Pick an agent\'s model on the model wheel, and choose its god avatar when you create or edit it.';

  @override
  String get whats_new_521_bubbles =>
      'Agent bubbles: turn them on in Settings and pinned agents stay on screen as chat bubbles while Ares is minimised. Tap one for a quick chat over whatever you are doing.';

  @override
  String get whats_new_521_local_models =>
      'Local models: cancel a download, a second tap says the model is already downloading, Gemma 4 E2B now uses tools, the speed counter works, and Hermes updates in place with only a few seconds\' restart.';

  @override
  String get whats_new_521_genui =>
      'Cards from Hermes\'s GenUI boards show in the chat, and replies can have collapsible sections.';

  @override
  String get whats_new_521_highlights =>
      'A new chat setting turns off the highlight on chats with unread replies. Requests for your input and running chats stay marked.';

  @override
  String get whats_new_521_return_key =>
      'On phones, Return adds a new line again; send with the send button.';

  @override
  String get whats_new_521_skate =>
      'Skate gets faster as you go, with more varied gaps, and every jump can still be cleared.';

  @override
  String get whats_new_522_fallbacks =>
      'Give each agent its own fallback models in New agent and Edit profile. They are tried in order when the agent\'s model is unavailable.';

  @override
  String get whats_new_522_fixes =>
      'The Rooms tab loads rooms again, and the Clone from profile label is no longer hidden in New agent.';

  @override
  String get whats_new_523_mentions =>
      'Type @ in any chat to tag an agent. Agents now come first, with their avatar and live status, and the list shows more rows while the keyboard is open.';

  @override
  String get whats_new_524_questions =>
      'Questions from an agent no longer disappear when you come back to Ares, and long answer options now wrap so you can read every word.';

  @override
  String get whats_new_512_slider =>
      'Dragging the thinking-effort slider to either end no longer replaces the model picker with a grey box.';

  @override
  String get whats_new_511_links =>
      'File links in replies now open inside Ares instead of asking for another app. Email and phone links open too.';

  @override
  String get whats_new_510_nextgen =>
      'Ares now uses the NextGen interface everywhere. Classic mode has been removed.';

  @override
  String get whats_new_510_picker =>
      'New model picker wheel: spin to a provider, tap it, then pick a model. Back returns to the providers.';

  @override
  String get whats_new_510_slider =>
      'The thinking-effort slider is taller, with an animated starfield that speeds up as effort rises.';

  @override
  String get whats_new_510_notifications =>
      'Notification settings now fit on one page, and Android can receive server push through the Hermes Mobile connector.';

  @override
  String get whats_new_510_phone_use =>
      'Phone use: with your permission, Hermes can read the screen, tap and type, check your calendar and contacts and draft messages, with approvals for every sensitive action.';

  @override
  String get whats_new_510_phone_use_ios =>
      'Phone use: with your permission, Hermes can check your calendar and contacts, use your location, open links and apps and draft messages and calls, with approvals for every sensitive action.';

  @override
  String get whats_new_506_play_packaging =>
      'The Play phone build no longer includes Android Auto support.';

  @override
  String get whats_new_505_context_meter =>
      'Always-on live context meter near the composer in Classic and NextGen. Shows live context-window usage as a percentage (green, amber, or red as the window fills, ~ for estimates, and — when unavailable) with a tap-to-open category breakdown.';

  @override
  String get whats_new_504_profiles =>
      'Switch server profiles directly in Classic and NextGen from one login on Dashboard-backed hosts that list profiles. Drafts, pins, projects, unread state and turn recovery stay separate per profile, and running turns and notification origins are preserved.';

  @override
  String get whats_new_503_dictation =>
      'When dictation ends, your text stays in the draft. Choose Continue to add more, then send when you\'re ready. Your speech service may still stop after a short pause.';

  @override
  String get whats_new_502_drafts =>
      'Unsent text is kept as a draft: switch to another chat and back, or leave a new chat, and what you typed is still there.';

  @override
  String get whats_new_500_workspace =>
      'Parallel workspace with tabs and side-by-side chats.';

  @override
  String get whats_new_500_terminals => 'Terminals and the Hermes CLI.';

  @override
  String get whats_new_500_fleet =>
      'Gateway fleet, remote profiles, Bots and Kanban.';

  @override
  String get whats_new_500_voice => 'GPT-Live voice.';

  @override
  String get whats_new_500_history =>
      'Session history, rewind and export, plus message search.';

  @override
  String get whats_new_500_models =>
      'Model picker settings to show or hide providers and models.';

  @override
  String get whats_new_500_fixes =>
      'Notification taps open the right chat, and queued prompts no longer run twice.';

  @override
  String get whats_new_500_languages => 'Arabic and Traditional Chinese.';

  @override
  String get dictation_paused_tap_to_continue =>
      'Dictation paused — tap to continue';

  @override
  String get server_profile_label => 'Server profile';

  @override
  String get server_profile_switch => 'Switch server profile';

  @override
  String get server_profile_sheet_title => 'Server profiles';

  @override
  String server_profile_server_default_subtitle(String profile) {
    return 'Use the server\'s default profile ($profile)';
  }

  @override
  String get server_profile_server_default_hint =>
      'Use the server\'s default profile';

  @override
  String get server_profile_unavailable_current =>
      'Selected profile is no longer listed on this server';

  @override
  String get server_profile_load_failed => 'Couldn\'t load server profiles';

  @override
  String get server_profile_unsupported =>
      'This server doesn\'t support profile switching. Your current connection stays active.';

  @override
  String get server_profile_auth_failed =>
      'Authentication was rejected while loading server profiles. Your current connection stays active.';

  @override
  String get server_profile_malformed =>
      'The server returned an unexpected profile list. Your current connection stays active.';

  @override
  String get server_profile_network_failed =>
      'Couldn\'t reach the server to load profiles. Your current connection stays active.';

  @override
  String get server_profile_save_failed =>
      'Couldn\'t save the selected server profile.';

  @override
  String get server_profile_switch_connection => 'Switch connection';

  @override
  String get server_profile_saved_connections => 'Saved connections';

  @override
  String get ng_local_title => 'Local Hermes';

  @override
  String get ng_local_run_on_device => 'Run Hermes on this device';

  @override
  String get ng_local_run_on_device_subtitle =>
      'Experimental offline basic chat using an on-device model. No cloud fallback.';

  @override
  String get ng_local_experimental_badge => 'Experimental · Basic chat';

  @override
  String get ng_local_experimental_notice =>
      'Experimental text-only local chat without agent tools or thinking mode. Runs only while Ares is in the foreground and never falls back to cloud or remote models.';

  @override
  String get ng_local_single_model_notice =>
      'This experimental build supports a single pinned model only (no model catalogue or search). No Hugging Face sign-in is required.';

  @override
  String get ng_local_runtime_section => 'Runtime & provenance';

  @override
  String get ng_local_fork_commit => 'Hermes fork';

  @override
  String get ng_local_upstream_base => 'Upstream base';

  @override
  String get ng_local_context_window => 'Context window';

  @override
  String get ng_local_model_section => 'Pinned model';

  @override
  String get ng_local_model_size_ram_note =>
      'Download size is ~639 MB, but running inference requires significantly more RAM (typically ~1.5–1.8 GiB in memory for model weights, KV cache, and Python runtime).';

  @override
  String get ng_local_device_preflight => 'Device check';

  @override
  String ng_local_ram_summary(String available, String total) {
    return '$available available of $total RAM';
  }

  @override
  String ng_local_storage_summary(String free) {
    return '$free free storage';
  }

  @override
  String get ng_local_storage_insufficient =>
      'Not enough free storage to download and verify the model.';

  @override
  String get ng_local_memory_low =>
      'Device memory is low; inference may be slow or unloaded by Android.';

  @override
  String get ng_local_download_model => 'Download model (~639 MB)';

  @override
  String get ng_local_start_without_model => 'Start without a local model';

  @override
  String get ng_connector_pair => 'Pair this phone';

  @override
  String get ng_connector_unpair => 'Unpair';

  @override
  String get ng_connector_pairing => 'Pairing…';

  @override
  String get ng_connector_relay_missing => 'Relay offline';

  @override
  String ng_connector_relay_missing_hint(String command) {
    return 'The Ares push relay is not running on the server. Install it with $command';
  }

  @override
  String ng_connector_this_phone(int received, int shown) {
    return 'This phone receives server push. $received received, $shown shown.';
  }

  @override
  String get ng_notify_section_device => 'On this device';

  @override
  String get ng_notify_section_server => 'Server push';

  @override
  String get ng_connector_title => 'Hermes Mobile connector';

  @override
  String get ng_connector_hint =>
      'Nous’s official plugin: push alerts when Hermes replies, needs an approval, asks a question or a cron job delivers.';

  @override
  String get ng_connector_checking => 'Checking';

  @override
  String get ng_connector_paired => 'Paired';

  @override
  String get ng_connector_not_paired => 'Not paired';

  @override
  String get ng_connector_not_paired_hint =>
      'Pair this phone to get notifications from the server, even when Ares is closed.';

  @override
  String get ng_connector_missing => 'Not installed';

  @override
  String get ng_connector_unavailable => 'Unavailable';

  @override
  String get ng_connector_plugin_page => 'Plugin page';

  @override
  String get ng_connector_announcement => 'Announcement';

  @override
  String get ng_connector_refresh => 'Refresh';

  @override
  String get ng_push_previews_title => 'Show message previews in notifications';

  @override
  String get ng_push_previews_off_hint =>
      'Notifications only say there is new activity, without any message text.';

  @override
  String get ng_push_previews_on_hint =>
      'Notifications show up to 240 characters of each finished reply. Only your Hermes server and this phone can read the text.';

  @override
  String get ng_push_previews_lock_title => 'Show previews on the lock screen';

  @override
  String get ng_push_previews_lock_off_hint =>
      'The lock screen only shows that there is new activity.';

  @override
  String get ng_push_previews_lock_on_hint =>
      'Anyone who can see your lock screen can read the previews.';

  @override
  String get ng_push_previews_unavailable =>
      'Message previews need server push paired with this connection, from a server that supports them. Pair above, or update the server push plugin.';

  @override
  String ng_connector_relay(String relay, String source) {
    return 'Relay $relay ($source)';
  }

  @override
  String ng_connector_missing_hint(String command) {
    return 'Install it on the server: $command';
  }

  @override
  String ng_local_download_offline(String size) {
    return 'Download for offline use ~$size';
  }

  @override
  String get ng_local_no_model_installed => 'No on-device model installed';

  @override
  String get ng_local_import_model => 'Import GGUF';

  @override
  String get ng_local_load_model => 'Load on-device model';

  @override
  String get ng_local_resume_download => 'Resume download';

  @override
  String get ng_local_pause_download => 'Pause';

  @override
  String get ng_local_cancel_download => 'Cancel';

  @override
  String get ng_local_already_downloading =>
      'This model is already downloading';

  @override
  String get ng_agent_status_working => 'Working';

  @override
  String get ng_agent_status_waiting => 'Waiting for you';

  @override
  String get ng_agent_status_error => 'Last turn failed';

  @override
  String get ng_local_retry_download => 'Retry download';

  @override
  String get ng_local_delete_model => 'Remove model';

  @override
  String get ng_local_verifying_model => 'Verifying SHA-256 checksum…';

  @override
  String get ng_local_downloading => 'Downloading';

  @override
  String get ng_skate_start => 'Tap to skate while you wait';

  @override
  String get ng_skate_again => 'Wiped out. Tap to go again';

  @override
  String get ng_skate_start_desktop =>
      'Click or press Space to skate while you wait';

  @override
  String get ng_skate_again_desktop =>
      'Wiped out. Click or press Space to go again';

  @override
  String get ng_skate_play => 'Tap to play';

  @override
  String get ng_skate_play_desktop => 'Click or press Space to play';

  @override
  String get ng_skate => 'Skate';

  @override
  String get ng_skate_subtitle => 'A one-button skateboard game';

  @override
  String get ng_skate_semantics =>
      'Skateboard game. Tap to jump over obstacles.';

  @override
  String get ng_local_model_ready => 'Model verified on device';

  @override
  String get ng_local_model_not_downloaded => 'Not downloaded';

  @override
  String get ng_local_start => 'Start Local Hermes';

  @override
  String get ng_local_stop => 'Stop Local Hermes';

  @override
  String get ng_local_use_this_device => 'Use this device';

  @override
  String get ng_local_starting => 'Starting Local Hermes…';

  @override
  String get ng_local_stopping => 'Stopping…';

  @override
  String get ng_local_running_status => 'Running on device (private loopback)';

  @override
  String get ng_local_stopped_status => 'Stopped';

  @override
  String get ng_local_device_account_label => 'This device (Local Hermes)';

  @override
  String get ng_local_on_device_loopback => 'On-device (private loopback)';

  @override
  String get ng_local_resuming_title => 'Starting Local Hermes on this device';

  @override
  String get ng_local_resuming_body =>
      'Waiting for the private on-device runtime and verified model to become ready. No cloud fallback will be used.';

  @override
  String get ng_local_open_setup => 'Open Local Hermes settings';

  @override
  String get ng_local_switch_gateway => 'Switch gateway';

  @override
  String get ng_local_unsupported_message =>
      'On-device Local Hermes is unavailable on this build or device.';

  @override
  String get ng_local_badge_on_device => 'On device';

  @override
  String get ng_local_full_subtitle =>
      'Run Hermes on this phone. Chat offline with the on-device model, or connect a cloud provider for tools.';

  @override
  String get ng_local_full_notice =>
      'Hermes runs on this device with its tools. The on-device model is text only and works only while Ares is open; cloud models can use tools and keep working in the background.';

  @override
  String get ng_local_greeting_checking => 'Hermes is running on this device.';

  @override
  String get ng_local_greeting_provider_required =>
      'No model is configured. Connect a cloud provider before starting a chat, or download the on-device model from Local Hermes settings.';

  @override
  String get ng_local_greeting_on_device =>
      'This chat uses the on-device model: text only, no tools, and it works only while Ares is open. Pick a cloud model to use tools.';

  @override
  String ng_local_greeting_tools(String model, String toolsets) {
    return '$model can use tools here: $toolsets.';
  }

  @override
  String ng_local_greeting_no_tools(String model) {
    return '$model has no tools turned on here, so it answers in text only.';
  }

  @override
  String ng_local_context_tokens(String tokens) {
    return '$tokens tokens';
  }

  @override
  String get ng_model_badge_on_device =>
      'On device · text only · foreground only';

  @override
  String ng_model_badge_tools(String toolsets) {
    return 'Tools: $toolsets';
  }

  @override
  String get ng_model_badge_no_tools => 'No tools';

  @override
  String get ng_cloud_providers => 'Cloud providers';

  @override
  String get ng_cloud_providers_subtitle =>
      'API keys and provider sign-in for Hermes on this device';

  @override
  String get ng_cloud_providers_intro =>
      'Add a key or sign in so Hermes on this device can use cloud models. What you type goes straight to Hermes on this device; Ares doesn\'t keep a copy.';

  @override
  String get ng_cloud_api_keys => 'API keys';

  @override
  String get ng_cloud_key_saved => 'Saved';

  @override
  String get ng_cloud_key_not_set => 'Not set';

  @override
  String ng_cloud_key_title(String provider) {
    return '$provider API key';
  }

  @override
  String get ng_cloud_key_field => 'API key';

  @override
  String get ng_cloud_key_save => 'Check and save';

  @override
  String get ng_cloud_key_remove => 'Remove key';

  @override
  String ng_cloud_key_saved_toast(String provider) {
    return '$provider key saved';
  }

  @override
  String ng_cloud_key_removed_toast(String provider) {
    return '$provider key removed';
  }

  @override
  String get ng_cloud_key_rejected =>
      'That key was rejected. Check it and try again.';

  @override
  String get ng_cloud_key_save_failed =>
      'Couldn\'t save the key. Nothing was changed.';

  @override
  String get ng_cloud_keys_unavailable =>
      'Couldn\'t load provider keys from Hermes on this device.';

  @override
  String get ng_cloud_no_keys => 'This Hermes doesn\'t list any provider keys.';

  @override
  String get ng_cloud_more => 'More';

  @override
  String get ng_cloud_default_model => 'Default model';

  @override
  String get ng_cloud_default_model_subtitle =>
      'Choose the model new chats use, local or cloud';

  @override
  String get ng_onboarding_cloud_title => 'Connect a cloud provider (optional)';

  @override
  String get ng_onboarding_cloud_body =>
      'The on-device model chats offline, text only. Connect a cloud provider to let Hermes use tools and keep working in the background. You can do this later in Settings → Local Hermes.';

  @override
  String get ng_onboarding_cloud_connect => 'Connect a cloud provider';

  @override
  String get ng_onboarding_cloud_skip => 'Skip for now';

  @override
  String get ng_local_background_title =>
      'Keep working in background for cloud models';

  @override
  String get ng_local_background_subtitle =>
      'Cloud-model chats keep running with a notification after you leave Ares. The on-device model only runs while Ares is open.';

  @override
  String get ng_local_background_permission_denied =>
      'Allow notifications for Ares to keep working in the background.';

  @override
  String get ng_local_background_unavailable =>
      'This build can\'t keep Hermes running in the background yet.';

  @override
  String get ng_local_background_failed =>
      'Couldn\'t change background operation. Try again.';

  @override
  String get ng_phone_use_title => 'Phone use';

  @override
  String get ng_phone_use_settings_subtitle =>
      'Let Hermes (on this phone or a remote server) use this phone';

  @override
  String get ng_phone_use_search_terms =>
      'phone use accessibility screen tap type calendar contacts remote server';

  @override
  String get ng_phone_use_unavailable =>
      'Phone use is not available on this device or in this Ares build.';

  @override
  String get ng_phone_use_save_failed => 'Could not save phone use settings.';

  @override
  String get ng_phone_use_intro_heading => 'Let Hermes use this phone';

  @override
  String get ng_phone_use_intro_body =>
      'Hermes can read the screen, tap and type for you, and use your calendar, contacts, SMS/call drafts, alarms, location, notifications and clipboard: only while this is on, only for the categories you allow, and it asks before changing anything. It never reads or types passwords and never acts inside Ares.';

  @override
  String get ng_phone_use_intro_body_ios =>
      'Hermes can check your calendar and contacts, use your location, open links and apps, draft messages and calls, and use your clipboard: only while this is on, only for the categories you allow, and it asks before changing anything.';

  @override
  String get ng_phone_use_play_note =>
      'The Google Play version of Ares does not include reading or controlling the screen.';

  @override
  String get ng_phone_use_intro_servers =>
      'On-device Hermes: works as is, nothing to install. It already includes the client-toolsets patch and the ares_phone plugin.\nRemote Hermes server: requires the client-toolsets patch and the ares_phone plugin on the server.';

  @override
  String get ng_phone_use_intro_servers_ios =>
      'Remote Hermes server: requires the client-toolsets patch and the ares_phone plugin on the server.';

  @override
  String get ng_phone_use_remote_guide_link =>
      'How to set up phone use on a remote Hermes server';

  @override
  String get ng_phone_use_master_on =>
      'On. New chats can use the categories below.';

  @override
  String get ng_phone_use_master_off => 'Off. Hermes cannot use this phone.';

  @override
  String get ng_phone_use_section_android_access => 'Android access';

  @override
  String get ng_phone_use_section_permissions => 'Permissions';

  @override
  String get ng_phone_use_reset_disclosures => 'Reset disclosures';

  @override
  String get ng_phone_use_section_categories => 'What Hermes may use';

  @override
  String get ng_phone_use_section_activity => 'Activity';

  @override
  String get ng_phone_use_clear_activity => 'Clear';

  @override
  String get ng_phone_use_no_activity => 'No phone actions yet.';

  @override
  String get ng_phone_use_allow_without_asking => 'Allow without asking';

  @override
  String get ng_phone_use_access_open => 'Open';

  @override
  String get ng_phone_use_status_on => 'On';

  @override
  String get ng_phone_use_status_granted => 'Granted';

  @override
  String get ng_phone_use_access_a11y_title => 'Accessibility service';

  @override
  String get ng_phone_use_access_a11y_fix =>
      'Needed to read and control the screen. Turn on \"Ares phone use\".';

  @override
  String get ng_phone_use_access_notifications_title => 'Notification access';

  @override
  String get ng_phone_use_access_notifications_fix =>
      'Optional: needed only to read notifications.';

  @override
  String get ng_phone_use_access_calendar_title => 'Calendar permission';

  @override
  String get ng_phone_use_access_calendar_fix =>
      'Optional: needed to read events.';

  @override
  String get ng_phone_use_access_contacts_title => 'Contacts permission';

  @override
  String get ng_phone_use_access_contacts_fix =>
      'Optional: needed to search contacts.';

  @override
  String get ng_phone_use_access_location_title => 'Location permission';

  @override
  String get ng_phone_use_access_location_fix =>
      'Optional: needed for location.';

  @override
  String get ng_phone_use_location_precise => 'Precise';

  @override
  String get ng_phone_use_location_approximate => 'Approximate';

  @override
  String get ng_phone_use_cat_screen_read_title => 'Read the screen';

  @override
  String get ng_phone_use_cat_screen_read_desc =>
      'What is on screen and screenshots (needs the accessibility service)';

  @override
  String get ng_phone_use_cat_screen_control_title => 'Control the screen';

  @override
  String get ng_phone_use_cat_screen_control_desc =>
      'Tap, type, swipe, scroll, back/home';

  @override
  String get ng_phone_use_cat_apps_title => 'Open apps and links';

  @override
  String get ng_phone_use_cat_apps_desc =>
      'Launch apps by name, open web links';

  @override
  String get ng_phone_use_cat_apps_desc_ios =>
      'Open apps by URL scheme, open web links';

  @override
  String get ng_phone_use_cat_calendar_title => 'Calendar';

  @override
  String get ng_phone_use_cat_calendar_desc =>
      'Read events; new events open in your calendar to save';

  @override
  String get ng_phone_use_cat_contacts_title => 'Contacts';

  @override
  String get ng_phone_use_cat_contacts_desc =>
      'Search names, numbers and emails';

  @override
  String get ng_phone_use_cat_messaging_title => 'SMS and call drafts';

  @override
  String get ng_phone_use_cat_messaging_desc =>
      'Opens a draft or the dialer; you press Send/Call';

  @override
  String get ng_phone_use_cat_alarms_title => 'Alarms and timers';

  @override
  String get ng_phone_use_cat_alarms_desc =>
      'Opens the Clock app with the alarm or timer';

  @override
  String get ng_phone_use_cat_location_title => 'Location';

  @override
  String get ng_phone_use_cat_location_desc =>
      'Last known location (no GPS is switched on)';

  @override
  String get ng_phone_use_cat_location_desc_ios =>
      'One-shot location while in use (no background tracking)';

  @override
  String get ng_phone_use_cat_notifications_title => 'Notifications';

  @override
  String get ng_phone_use_cat_notifications_desc =>
      'Read current notifications (needs notification access)';

  @override
  String get ng_phone_use_cat_clipboard_title => 'Clipboard';

  @override
  String get ng_phone_use_cat_clipboard_desc => 'Read and copy text';

  @override
  String get ng_phone_use_disclosure_accessibility_title =>
      'Accessibility access disclosure';

  @override
  String get ng_phone_use_disclosure_accessibility_body =>
      'When you ask Hermes to read or control your screen, Ares uses Android Accessibility to read on-screen text, interactive elements, the foreground app name, and (if requested) screenshots, and to perform taps, typing, swipes, scrolls, and navigation on your behalf. Password fields and Ares\'s own screens are always blocked.';

  @override
  String get ng_phone_use_disclosure_notifications_title =>
      'Notification access disclosure';

  @override
  String get ng_phone_use_disclosure_notifications_body =>
      'When you ask Hermes to check your notifications, Ares reads your currently active notifications. Notifications are never buffered or collected in the background.';

  @override
  String get ng_phone_use_disclosure_calendar_title =>
      'Calendar access disclosure';

  @override
  String get ng_phone_use_disclosure_calendar_body =>
      'When you ask Hermes to check your schedule, Ares reads events from your device calendar (read-only; creating an event opens your calendar app for you to save).';

  @override
  String get ng_phone_use_disclosure_contacts_title =>
      'Contacts access disclosure';

  @override
  String get ng_phone_use_disclosure_contacts_body =>
      'When you ask Hermes to find a contact, Ares searches contact names, phone numbers, and email addresses on your device.';

  @override
  String get ng_phone_use_disclosure_location_title =>
      'Location access disclosure';

  @override
  String get ng_phone_use_disclosure_location_body =>
      'When you ask Hermes for your location, Ares reads your device\'s last known location (without turning on continuous GPS tracking).';

  @override
  String get ng_phone_use_disclosure_location_body_ios =>
      'When you ask Hermes for your location, Ares requests a one-shot location fix while the app is in use (without continuous or background tracking).';

  @override
  String get ng_phone_use_disclosure_usage_note =>
      'How this data is used: it is accessed only while Phone use and its category are switched on, and only when needed to carry out your request. It is sent only to the Hermes server you connected (or processed on-device by your local Hermes) and is not shared with third parties by Ares.';

  @override
  String get ng_phone_use_disclosure_not_now => 'Not now';

  @override
  String get ng_phone_use_disclosure_agree => 'Agree & continue';

  @override
  String get ng_phone_use_remote_guide_title => 'Remote server setup';

  @override
  String get ng_phone_use_remote_guide_open_github => 'Open on GitHub';

  @override
  String get ng_phone_use_remote_guide_browser_error =>
      'Could not open the browser.';

  @override
  String get ng_phone_use_remote_guide_load_error =>
      'The setup guide could not be loaded.';

  @override
  String get ng_phone_use_approval_title => 'Allow this phone action?';

  @override
  String ng_phone_use_desc_tap_element(String elementId) {
    return 'Tap element $elementId';
  }

  @override
  String ng_phone_use_desc_long_press_element(String elementId) {
    return 'Long-press element $elementId';
  }

  @override
  String ng_phone_use_desc_tap_at(String x, String y) {
    return 'Tap at ($x, $y)';
  }

  @override
  String ng_phone_use_desc_long_press_at(String x, String y) {
    return 'Long-press at ($x, $y)';
  }

  @override
  String ng_phone_use_desc_type(int count, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Type $count characters: “$text”',
      one: 'Type $count character: “$text”',
    );
    return '$_temp0';
  }

  @override
  String ng_phone_use_desc_swipe(String x1, String y1, String x2, String y2) {
    return 'Swipe from ($x1, $y1) to ($x2, $y2)';
  }

  @override
  String ng_phone_use_desc_scroll(String direction) {
    return 'Scroll $direction';
  }

  @override
  String ng_phone_use_desc_navigate(String action) {
    return 'Press $action';
  }

  @override
  String ng_phone_use_desc_open_app(String app) {
    return 'Open the app “$app”';
  }

  @override
  String ng_phone_use_desc_open_url(String url) {
    return 'Open $url';
  }

  @override
  String ng_phone_use_desc_calendar_create(String title) {
    return 'Open Calendar with “$title” (you still tap Save)';
  }

  @override
  String ng_phone_use_desc_sms_draft(String recipient) {
    return 'Open an SMS draft to $recipient (you still press Send)';
  }

  @override
  String ng_phone_use_desc_call_draft(String number) {
    return 'Open the dialer with $number (you still press Call)';
  }

  @override
  String ng_phone_use_desc_timer(String seconds) {
    return 'Start a $seconds s timer';
  }

  @override
  String get ng_phone_use_desc_show_alarms => 'Show alarms';

  @override
  String ng_phone_use_desc_set_alarm(String time) {
    return 'Set an alarm for $time';
  }

  @override
  String ng_phone_use_desc_clipboard_write(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copy $count characters to the clipboard',
      one: 'Copy $count character to the clipboard',
    );
    return '$_temp0';
  }

  @override
  String ng_phone_use_desc_generic(String tool) {
    return 'Run $tool';
  }

  @override
  String get ng_desktop_local_error_not_installed =>
      'Hermes is not installed on this computer yet.';

  @override
  String ng_desktop_local_error_exited(String code) {
    return 'Hermes exited during startup (exit code $code).';
  }

  @override
  String ng_desktop_local_error_crashed(String code) {
    return 'Hermes stopped unexpectedly (exit code $code).';
  }

  @override
  String get ng_desktop_local_error_health_timeout =>
      'Hermes took too long to become ready.';

  @override
  String get ng_desktop_local_error_spawn_failed =>
      'Could not start Hermes on this computer.';

  @override
  String get ng_desktop_local_account_label => 'This computer (Local Hermes)';

  @override
  String get ng_desktop_local_run_on_computer => 'Run Hermes on this computer';

  @override
  String get ng_desktop_local_run_subtitle =>
      'Install and run Hermes locally with local models or cloud providers.';

  @override
  String get ng_desktop_local_badge_computer => 'This computer';

  @override
  String get ng_desktop_local_use_this_computer => 'Use this computer';

  @override
  String ng_desktop_local_running_on_port(String port) {
    return 'Running on this computer (port $port)';
  }

  @override
  String get ng_desktop_local_resuming_title =>
      'Starting Local Hermes on this computer';

  @override
  String get ng_desktop_local_resuming_body =>
      'Waiting for Local Hermes on this computer to become ready.';

  @override
  String get ng_desktop_local_connect_this_mac =>
      'Connect to Hermes on this Mac';

  @override
  String get ng_desktop_local_connect_this_mac_subtitle =>
      'Look for a Hermes dashboard already running on this computer (port 9119).';

  @override
  String get ng_desktop_local_connect_this_mac_not_found =>
      'No Hermes dashboard was found on localhost port 9119. Start Hermes on this computer first, then try again.';

  @override
  String get ng_desktop_local_connect_this_mac_found =>
      'Found Hermes on localhost port 9119.';

  @override
  String get ng_desktop_local_hermes_section => 'Hermes on this computer';

  @override
  String get ng_desktop_local_notice =>
      'Ares manages a private Hermes installation in its own folder, separate from any existing Hermes setup on this computer.';

  @override
  String get ng_desktop_local_checking => 'Checking local Hermes installation…';

  @override
  String get ng_desktop_local_not_installed => 'Not installed';

  @override
  String get ng_desktop_local_not_installed_body =>
      'Download and install the latest official Hermes release into Ares’s private folder.';

  @override
  String get ng_desktop_local_install => 'Install Hermes';

  @override
  String get ng_desktop_local_installing => 'Installing Hermes…';

  @override
  String get ng_desktop_local_updating => 'Updating Hermes…';

  @override
  String get ng_desktop_local_cancel_install => 'Cancel';

  @override
  String ng_desktop_local_installed_version(String version) {
    return 'Installed (v$version)';
  }

  @override
  String get ng_desktop_local_installed_unknown => 'Installed';

  @override
  String ng_desktop_local_update_available(String version) {
    return 'Update available (v$version)';
  }

  @override
  String get ng_desktop_local_update => 'Update';

  @override
  String ng_desktop_local_restart_pending(String version) {
    return 'Hermes $version is ready. Restart to finish updating; it takes a few seconds.';
  }

  @override
  String get ng_desktop_local_restart_update => 'Restart to update';

  @override
  String get ng_desktop_local_install_failed => 'Installation failed';

  @override
  String ng_desktop_local_install_failed_code(String code) {
    return 'Installation failed (exit code $code)';
  }

  @override
  String get ng_desktop_local_retry_install => 'Try again';

  @override
  String get ng_desktop_local_view_log => 'View log';

  @override
  String get ng_desktop_local_log_title => 'Local Hermes logs';

  @override
  String get ng_desktop_local_log_install_tab => 'Installer';

  @override
  String get ng_desktop_local_log_server_tab => 'Server';

  @override
  String get ng_desktop_local_log_empty => 'No log output yet.';

  @override
  String get ng_desktop_local_log_copied => 'Log copied';

  @override
  String get ng_desktop_local_models_section => 'Local models';

  @override
  String get ng_desktop_local_models_start_hint =>
      'Start Local Hermes above to check hardware fit, download models, and manage the local model server.';

  @override
  String get ng_desktop_local_models_unavailable =>
      'This Hermes version does not expose the local models API. Update Hermes to manage local models here.';

  @override
  String get ng_desktop_local_hardware_title => 'Hardware & engine';

  @override
  String ng_desktop_local_hardware_unified(String vram) {
    return 'Unified memory: $vram';
  }

  @override
  String ng_desktop_local_hardware_vram(String vram) {
    return 'GPU memory: $vram';
  }

  @override
  String ng_desktop_local_hardware_ram(String available, String total) {
    return 'System RAM: $available free of $total';
  }

  @override
  String ng_desktop_local_engine_installed(String backend) {
    return 'Local model engine ready ($backend)';
  }

  @override
  String get ng_desktop_local_engine_not_installed =>
      'Local model engine not installed yet';

  @override
  String get ng_desktop_local_engine_install => 'Install engine';

  @override
  String get ng_desktop_local_server_running => 'Model server running';

  @override
  String get ng_desktop_local_server_stopped => 'Model server stopped';

  @override
  String get ng_desktop_local_server_start => 'Start server';

  @override
  String get ng_desktop_local_server_stop => 'Stop server';

  @override
  String get ng_desktop_local_catalog_section => 'Model catalog';

  @override
  String get ng_desktop_local_catalog_empty => 'No catalog models available.';

  @override
  String get ng_desktop_local_custom_models_section =>
      'Downloaded & imported models';

  @override
  String get ng_desktop_local_phone_section => 'Small models';

  @override
  String ng_desktop_local_phone_ram(String ram) {
    return '$ram RAM';
  }

  @override
  String get ng_desktop_local_phone_tools => 'Tools';

  @override
  String get ng_desktop_local_phone_chat => 'Basic chat only';

  @override
  String get ng_desktop_local_pill_recommended => 'Recommended';

  @override
  String get ng_desktop_local_pill_active => 'Active';

  @override
  String get ng_desktop_local_pill_loaded => 'Loaded';

  @override
  String get ng_desktop_local_pill_downloaded => 'Downloaded';

  @override
  String get ng_desktop_local_pill_too_big => 'Too large';

  @override
  String get ng_desktop_local_pill_needs_ram => 'Uses RAM';

  @override
  String get ng_desktop_local_pill_fits_gpu => 'Fits GPU';

  @override
  String get ng_desktop_local_pill_vision => 'Vision';

  @override
  String get ng_desktop_local_pill_needs_engine => 'Engine update needed';

  @override
  String get ng_desktop_local_action_download => 'Download';

  @override
  String get ng_desktop_local_action_activate => 'Activate';

  @override
  String get ng_desktop_local_action_eject => 'Unload';

  @override
  String get ng_desktop_local_action_delete => 'Delete';

  @override
  String ng_desktop_local_delete_confirm(String model) {
    return 'Delete $model from this computer?';
  }

  @override
  String get ng_desktop_local_job_paused => 'Paused';

  @override
  String get ng_desktop_local_hf_section => 'Search Hugging Face GGUFs';

  @override
  String get ng_desktop_local_hf_hint =>
      'Search GGUF models (e.g. Qwen3, Llama, Gemma)…';

  @override
  String get ng_desktop_local_hf_search => 'Search';

  @override
  String get ng_desktop_local_hf_no_results =>
      'No matching GGUF repositories found.';

  @override
  String ng_desktop_local_hf_files_title(String repo) {
    return 'GGUF files in $repo';
  }

  @override
  String get ng_desktop_local_hf_no_files =>
      'No servable GGUF files found in this repository.';

  @override
  String get ng_desktop_local_sideload_title => 'Import a local GGUF file';

  @override
  String get ng_desktop_local_sideload_subtitle =>
      'Register a .gguf file already on this computer without copying it when possible.';

  @override
  String get ng_desktop_local_sideload_button => 'Import GGUF';

  @override
  String ng_desktop_local_sideload_success(String model) {
    return 'Imported $model';
  }

  @override
  String ng_desktop_local_catalog_engine_hint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more models appear',
      one: '1 more model appears',
    );
    return '$_temp0 once the latest Hermes and its model engine are installed.';
  }

  @override
  String get ng_room_send_unsupported =>
      'This gateway does not support room messages. Update the gateway, then recheck.';

  @override
  String get ng_room_send_denied =>
      'The gateway denied this room message. Check your connection permissions, then recheck.';

  @override
  String get ng_room_send_owner_unreachable =>
      'The gateway that owns this room did not answer. Check its availability, then recheck.';

  @override
  String get ng_room_send_worker_unavailable =>
      'The room worker is unavailable. Ask the gateway operator to check the worker, then recheck. The room control status is not worker readiness.';

  @override
  String get ng_room_send_runtime_required =>
      'The room worker is unavailable. Ask the gateway operator to check the worker, then recheck.';

  @override
  String get ng_room_send_account_denied =>
      'The gateway denied this room message. Check your connection permissions and selected account, then recheck.';

  @override
  String get ng_room_send_approval_pending =>
      'The room is waiting for approval. Review its pending actions, then recheck.';

  @override
  String get ng_room_send_room_missing =>
      'This room is no longer available. Recheck the room before sending.';

  @override
  String get ng_room_send_unconfirmed =>
      'The gateway could not confirm this room message. Recheck the room before retrying.';

  @override
  String get ng_room_send_not_admitted =>
      'This attempt was not admitted. Your draft and files are kept.';

  @override
  String get ng_room_send_unknown_kept =>
      'Delivery is unconfirmed. Your draft and files are kept. Retry uses the same message ID, not a new message.';

  @override
  String ng_room_send_rpc_code(String explanation, int code) {
    return '$explanation (RPC $code)';
  }

  @override
  String get ng_room_execution_problem =>
      'Room execution reported a problem. Recheck the room status.';

  @override
  String get ng_host_browser_zoom_in => 'Zoom in';

  @override
  String get ng_host_browser_zoom_out => 'Zoom out';

  @override
  String get ng_host_browser_zoom_reset => 'Reset to fit';

  @override
  String get ng_host_browser_title => 'Host browser';

  @override
  String get ng_host_browser_more_subtitle =>
      'Watch the browser Hermes uses on its own computer';

  @override
  String get ng_host_browser_not_installed_title => 'Not set up on this Hermes';

  @override
  String get ng_host_browser_not_installed_body =>
      'This Hermes server needs the ares_browser_view plugin. Copy it into the server\'s plugins folder, enable it and restart the dashboard.';

  @override
  String get ng_host_browser_open_guide => 'Open the setup guide';

  @override
  String get ng_host_browser_not_configured_title =>
      'No browser on this Hermes';

  @override
  String get ng_host_browser_not_configured_body =>
      'This Hermes profile has no Camofox browser configured (CAMOFOX_URL).';

  @override
  String get ng_host_browser_unreachable_title =>
      'The browser isn\'t answering';

  @override
  String get ng_host_browser_unreachable_body =>
      'Hermes can\'t reach its Camofox browser. Check that it is running on the Hermes computer.';

  @override
  String get ng_host_browser_no_tabs_title => 'Nothing open';

  @override
  String get ng_host_browser_no_tabs_body =>
      'When Hermes opens a page with its browser tools, it appears here.';

  @override
  String get ng_host_browser_error_title => 'Couldn\'t load the host browser';

  @override
  String get ng_host_browser_untitled => 'Untitled page';

  @override
  String get ng_host_browser_pages => 'Open pages';

  @override
  String get ng_host_browser_control => 'Control';

  @override
  String get ng_host_browser_control_off =>
      'Watching only. Switch on to tap, scroll and type in the page.';

  @override
  String get ng_host_browser_control_on =>
      'Your taps and typing go to the browser on the Hermes computer. Hermes may be using it at the same time.';

  @override
  String ng_host_browser_picture_of(String title) {
    return 'Live picture of $title';
  }

  @override
  String get ng_host_browser_address_hint => 'Web address';

  @override
  String get ng_host_browser_go => 'Go';

  @override
  String get ng_host_browser_type_hint => 'Type into the page';

  @override
  String get ng_host_browser_send_text => 'Send text';

  @override
  String get ng_host_browser_back => 'Back';

  @override
  String get ng_host_browser_forward => 'Forward';

  @override
  String get ng_host_browser_reload => 'Reload';

  @override
  String ng_host_browser_press_key(String key) {
    return 'Press $key';
  }

  @override
  String get ng_host_browser_tab_closed => 'That page was closed.';

  @override
  String get ng_host_browser_address_refused =>
      'Only web addresses (http or https) can be opened.';

  @override
  String get ng_host_browser_input_refused =>
      'The browser didn\'t accept that.';

  @override
  String get ng_sidebar_agents_setting_title => 'Show agents in the sidebar';

  @override
  String get ng_sidebar_agents_setting_subtitle =>
      'List agents, group chats and agent sessions above your recent chats';

  @override
  String get ng_sidebar_agents_expand => 'Expand Agents section';

  @override
  String get ng_sidebar_agents_collapse => 'Collapse Agents section';

  @override
  String get ng_sidebar_agents_open_menu => 'Open Agents';

  @override
  String get ng_sidebar_order => 'Sidebar order';

  @override
  String get ng_sidebar_groups_first => 'Groups first';

  @override
  String get ng_sidebar_agents_first => 'Agents first';

  @override
  String get ng_sidebar_agents_group_chats => 'Group chats';

  @override
  String get ng_sidebar_agents_sessions => 'Agent sessions';

  @override
  String ng_sidebar_agents_show_all(int count) {
    return 'Show all ($count)';
  }

  @override
  String get ng_sidebar_agents_show_less => 'Show fewer';

  @override
  String get ng_sidebar_agents_loading => 'Loading agents…';

  @override
  String get ng_sidebar_agents_empty => 'No agents yet';

  @override
  String get ng_sidebar_agents_load_failed => 'Could not load agents';

  @override
  String get ng_agent_browser_title => 'Agent browser';

  @override
  String get ng_agent_browser_settings_subtitle =>
      'Let Hermes open and drive web pages inside Ares while you watch';

  @override
  String get ng_agent_browser_search_terms =>
      'agent browser webview preview click type automate';

  @override
  String get ng_auto_notifications_title =>
      'Android Auto message notifications';

  @override
  String get ng_auto_notifications_hint =>
      'While Android Auto is connected, replies are sent to the car to be read aloud, with voice reply, even when Ares is open on this phone.';

  @override
  String get ng_auto_notifications_search_terms =>
      'android auto car driving messages read aloud voice reply notifications';

  @override
  String get ng_agent_browser_settings_desc =>
      'Hermes can open web pages inside Ares, read them and click or type in them while you watch. Pages run in Ares’s own browser storage on this device. Hermes never sees passwords or card fields, and you can take over at any time.';

  @override
  String get ng_agent_browser_not_available_linux => 'Not available on Linux';

  @override
  String get ng_agent_browser_clear_data => 'Clear browsing data';

  @override
  String get ng_agent_browser_clear_data_subtitle =>
      'Remove cookies and site storage kept by the Agent browser on this device';

  @override
  String get ng_agent_browser_clear_data_confirm_title =>
      'Clear Agent browser data?';

  @override
  String get ng_agent_browser_clear_data_confirm_body =>
      'This signs you out of websites open in the Agent browser and removes their cookies and local storage on this device.';

  @override
  String get ng_agent_browser_clear_data_done => 'Agent browser data cleared';

  @override
  String get ng_agent_browser_hermes_driving => 'Hermes is driving';

  @override
  String get ng_agent_browser_user_control => 'You’re in control';

  @override
  String get ng_agent_browser_take_over => 'Take over';

  @override
  String get ng_agent_browser_hand_back => 'Hand back';

  @override
  String get ng_agent_browser_take_over_hint => 'Take over to interact';

  @override
  String get ng_agent_browser_back => 'Back';

  @override
  String get ng_agent_browser_forward => 'Forward';

  @override
  String get ng_agent_browser_reload => 'Reload';

  @override
  String get ng_agent_browser_stop => 'Stop loading';

  @override
  String get ng_agent_browser_open_external => 'Open in system browser';

  @override
  String get ng_agent_browser_close => 'Close Agent browser';

  @override
  String get ng_agent_browser_collapse => 'Minimise Agent browser';

  @override
  String get ng_agent_browser_expand => 'Open Agent browser';

  @override
  String get ng_agent_browser_url_hint => 'Enter a web address';

  @override
  String get ng_agent_browser_edit_url => 'Edit address';

  @override
  String get ng_agent_browser_activity_title => 'Agent activity';

  @override
  String get ng_agent_browser_activity_empty =>
      'No agent actions yet on this page.';

  @override
  String get ng_agent_browser_consent_title =>
      'Hermes wants to open a page in Ares';

  @override
  String get ng_agent_browser_consent_body =>
      'Turn on the Agent browser so Hermes can open and drive web pages beside the chat. Passwords and card fields stay hidden, and you can take over any time.';

  @override
  String get ng_agent_browser_consent_turn_on => 'Turn on Agent browser';

  @override
  String get ng_agent_browser_consent_not_now => 'Not now';

  @override
  String get ng_agent_browser_linux_notice =>
      'Agent browser is not available on Linux.';

  @override
  String get ng_agent_browser_empty_hint =>
      'Enter a web address above to sign in or browse, then hand back to Hermes when ready.';

  @override
  String get ng_agent_browser_open_menu => 'Open Agent browser';

  @override
  String get ng_agent_browser_enable_prompt_title => 'Turn on Agent browser?';

  @override
  String get ng_agent_browser_enable_and_open => 'Turn on & open';

  @override
  String get ng_agent_browser_dismiss => 'Dismiss';

  @override
  String ng_agent_browser_act_clicked(String target) {
    return 'Clicked ‘$target’';
  }

  @override
  String ng_agent_browser_act_typed(String target) {
    return 'Typed into ‘$target’';
  }

  @override
  String ng_agent_browser_act_hovered(String target) {
    return 'Hovered ‘$target’';
  }

  @override
  String ng_agent_browser_act_pressed(String target) {
    return 'Pressed ‘$target’';
  }

  @override
  String get ng_agent_browser_act_scrolled => 'Scrolled page';

  @override
  String get ng_agent_browser_act_read => 'Read page';

  @override
  String get ng_host_browser_chat_setting_title =>
      'Show the host browser in chats';

  @override
  String get ng_host_browser_chat_setting_subtitle =>
      'A bar above the message box while Hermes uses the browser on its own computer. Tap it to watch.';

  @override
  String get ng_host_browser_dock_open => 'Watch the host browser';

  @override
  String get ng_host_browser_dock_using => 'Hermes is using its browser';

  @override
  String get ng_host_browser_install => 'Install on this server';

  @override
  String get ng_host_browser_install_confirm_title =>
      'Install the Host browser plugin?';

  @override
  String get ng_host_browser_install_confirm_body =>
      'Ares will ask this Hermes server to download the ares_browser_view plugin from github.com/rusty4444/ares and switch it on. The plugin adds the pages Ares reads the browser picture from, behind the dashboard\'s own sign-in. It adds no tools and changes nothing for the model.';

  @override
  String get ng_host_browser_installing => 'Installing…';

  @override
  String get ng_host_browser_install_failed => 'The plugin was not installed.';

  @override
  String get ng_host_browser_restart_title => 'Installed. Restart to finish';

  @override
  String get ng_host_browser_restart_body =>
      'The plugin is on the server, but this Hermes loads it only when it starts. Restart the gateway from Host, then come back here. A restart interrupts running chats.';

  @override
  String get ng_host_browser_open_host => 'Open Host';

  @override
  String get ng_host_browser_setup_link => 'Set up on the server';

  @override
  String get ng_core_handoff_title => 'Group task completion';

  @override
  String get ng_core_handoff_supported =>
      'This connected server supports group task completion handoff.';

  @override
  String get ng_core_handoff_update =>
      'Core support is missing. Use SSH maintenance below to check whether this existing server can be safely updated. Plugins cannot add this Core feature.';

  @override
  String get ng_core_handoff_unknown =>
      'Could not verify this server’s Core capability. No update has been attempted.';

  @override
  String get ng_server_plugins_title => 'Server plugins';

  @override
  String get ng_server_plugins_more_subtitle =>
      'Install what Ares features need on your Hermes';

  @override
  String get ng_server_plugins_intro =>
      'These plugins run on your Hermes server. Ares asks Hermes to download one and switch it on; nothing is installed until you confirm.';

  @override
  String get ng_server_plugins_restart_note =>
      'If a plugin does not work after installing, restart the gateway from Host. A restart interrupts running chats.';

  @override
  String get ng_server_plugins_state_on => 'Installed';

  @override
  String get ng_server_plugins_state_off => 'Installed, switched off';

  @override
  String get ng_server_plugins_state_missing => 'Not installed';

  @override
  String get ng_server_plugins_enable => 'Switch on';

  @override
  String ng_server_plugins_confirm_title(String name) {
    return 'Install $name?';
  }

  @override
  String ng_server_plugins_confirm_body(String name, String source) {
    return 'Ares will ask this Hermes server to download $name from $source and switch it on.';
  }

  @override
  String ng_server_plugins_installed(String name) {
    return '$name is installed.';
  }

  @override
  String get ng_server_plugins_unavailable =>
      'This Hermes cannot list or install plugins from Ares.';

  @override
  String get ng_server_plugins_also_needed => 'Also needed';

  @override
  String get ng_server_plugins_host_browser_for =>
      'Host browser: shows the browser Hermes uses on its own computer.';

  @override
  String get ng_server_plugins_camofox_for =>
      'The browser Hermes drives, which Host browser shows.';

  @override
  String get ng_server_plugins_camofox_note =>
      'A Camofox browser server, with CAMOFOX_URL set on the Hermes server.';

  @override
  String get ng_server_plugins_mobile_push_for =>
      'Background notifications over UnifiedPush.';

  @override
  String get ng_server_plugins_mobile_push_note =>
      'A signing key and settings on the server. See the push setup guide.';

  @override
  String get ng_server_plugins_connector_for =>
      'Pairs this device for push notifications.';

  @override
  String get ng_server_plugins_connector_note =>
      'A push relay the connector can reach, such as the Ares push relay.';

  @override
  String get ng_server_plugins_relay_for =>
      'Delivers the connector\'s notifications to Ares.';

  @override
  String get ng_server_plugins_relay_note =>
      'The relay service itself, started on the server with install.sh from the Ares repository.';

  @override
  String get ng_server_plugins_phone_for =>
      'Phone use when the chat runs on this server instead of on the phone.';

  @override
  String get ng_server_plugins_phone_note =>
      'A Hermes with client tool support. Older servers need the patch in the phone use guide.';

  @override
  String ng_sidebar_agent_sessions_show(String name) {
    return 'Show $name\'s sessions';
  }

  @override
  String ng_sidebar_agent_sessions_hide(String name) {
    return 'Hide $name\'s sessions';
  }

  @override
  String get ng_room_settings => 'Room settings';

  @override
  String get ng_room_image_section => 'Room image';

  @override
  String get ng_room_image_choose => 'Choose image';

  @override
  String get ng_room_image_use_faces => 'Use member faces';

  @override
  String get ng_room_image_device_only => 'This image is kept on this device.';

  @override
  String get ng_room_image_too_large =>
      'That image is too large. Choose one under 15 MB.';

  @override
  String get ng_room_image_unreadable =>
      'Could not read that image. Choose a PNG, JPEG, WebP or GIF.';

  @override
  String get ng_room_image_save_failed => 'Could not save that room image.';

  @override
  String get ng_room_name_section => 'Room name';

  @override
  String get ng_room_name_save => 'Save name';

  @override
  String get ng_room_name_saved => 'Room renamed.';

  @override
  String get ng_room_context_section => 'Room context';

  @override
  String get ng_room_context_optional => 'Optional';

  @override
  String get ng_room_purpose_label => 'Purpose';

  @override
  String get ng_room_purpose_hint => 'What this room is for';

  @override
  String get ng_room_notes_label => 'Shared notes';

  @override
  String get ng_room_notes_hint =>
      'Background details every member should keep in mind';

  @override
  String get ng_room_who_replies => 'Who replies';

  @override
  String get ng_room_routing_everyone => 'Everyone';

  @override
  String get ng_room_routing_lead => 'Lead';

  @override
  String get ng_room_routing_auto => 'Auto';

  @override
  String get ng_room_lead_label => 'Lead member';

  @override
  String get ng_room_lead_required => 'Choose a lead member.';

  @override
  String get ng_room_context_next_message =>
      'Members see these changes from the next message.';

  @override
  String get ng_room_context_save => 'Save context';

  @override
  String get ng_room_context_saved => 'Room context saved.';

  @override
  String ng_room_context_create_failed(String error) {
    return 'Room created, but its context could not be saved: $error';
  }

  @override
  String get ng_room_members_section => 'Members';

  @override
  String get ng_room_members_idle_note =>
      'Members can only be changed while the room is idle.';

  @override
  String get ng_room_members_peer_locked =>
      'Agents from other gateways stay in this room.';

  @override
  String get ng_room_members_save => 'Save members';

  @override
  String get ng_room_members_saved => 'Room members updated.';

  @override
  String get ng_room_changed_reloaded =>
      'This room changed. Reloaded the latest settings.';

  @override
  String get ng_room_disband_section => 'Danger zone';

  @override
  String get ng_room_disband => 'Disband room';

  @override
  String get ng_room_disband_hint =>
      'Disbanding permanently closes this room and stops its work.';

  @override
  String ng_room_disband_confirm_title(String name) {
    return 'Disband $name?';
  }

  @override
  String get ng_room_disband_confirm_body =>
      'This is permanent and cannot be undone. Any running work in this room will be stopped.';

  @override
  String get ng_room_disbanded => 'Room disbanded.';

  @override
  String ng_room_options(String name) {
    return 'Options for $name';
  }

  @override
  String get ng_room_no_server_settings =>
      'This Hermes server does not support changing room settings from Ares.';

  @override
  String get ng_h1se_inbox_title => 'Inbox';

  @override
  String get ng_h1se_inbox_running => 'Running';

  @override
  String get ng_h1se_inbox_unread => 'Unread';

  @override
  String ng_h1se_inbox_unread_count(int count) {
    return '$count unread';
  }

  @override
  String get ng_h1se_inbox_no_preview => 'No preview available';

  @override
  String get ng_h1se_inbox_empty_title => 'Inbox is empty';

  @override
  String get ng_h1se_inbox_empty_body =>
      'Scheduled jobs set to deliver to your Inbox will appear here.';

  @override
  String get ng_h1se_inbox_load_failed => 'Could not load Inbox';

  @override
  String get ng_h1se_inbox_mark_read => 'Mark as read';

  @override
  String get ng_h1se_inbox_mark_unread => 'Mark as unread';

  @override
  String get ng_h1se_inbox_mark_read_failed => 'Could not update read state';

  @override
  String get ng_h1se_inbox_search_hint => 'Filter inbox runs';

  @override
  String get ng_h1se_inbox_refresh => 'Refresh inbox';

  @override
  String get ng_h1se_hk_title => 'Session housekeeping';

  @override
  String get ng_h1se_hk_subtitle =>
      'Stats, bulk delete, prune, export and import';

  @override
  String get ng_h1se_hk_stats_section => 'Store stats';

  @override
  String get ng_h1se_hk_stat_total => 'Total';

  @override
  String get ng_h1se_hk_stat_active => 'Active';

  @override
  String get ng_h1se_hk_stat_archived => 'Archived';

  @override
  String get ng_h1se_hk_stat_messages => 'Messages';

  @override
  String get ng_h1se_hk_actions_section => 'Maintenance';

  @override
  String ng_h1se_hk_delete_empty(int count) {
    return 'Delete empty chats ($count)';
  }

  @override
  String get ng_h1se_hk_delete_empty_none => 'No empty chats to delete';

  @override
  String ng_h1se_hk_delete_empty_confirm_title(int count) {
    return 'Delete $count empty chats?';
  }

  @override
  String ng_h1se_hk_delete_empty_confirm_body(int count) {
    return 'This permanently removes $count ended empty chats. Active and archived chats are kept.';
  }

  @override
  String ng_h1se_hk_deleted_empty_result(int count) {
    return 'Deleted $count empty chats.';
  }

  @override
  String get ng_h1se_hk_prune => 'Prune old chats';

  @override
  String get ng_h1se_hk_prune_subtitle =>
      'Remove ended chats older than a set number of days';

  @override
  String get ng_h1se_hk_prune_days_label => 'Older than (days)';

  @override
  String get ng_h1se_hk_prune_include_archived => 'Include archived chats';

  @override
  String get ng_h1se_hk_prune_preview => 'Check how many match';

  @override
  String get ng_h1se_hk_prune_invalid_days => 'Enter at least 1 day.';

  @override
  String get ng_h1se_hk_prune_none_matched =>
      'No ended chats match that age cutoff.';

  @override
  String ng_h1se_hk_prune_confirm_title(int count) {
    return 'Prune $count chats?';
  }

  @override
  String ng_h1se_hk_prune_confirm_body(int count, int days) {
    return '$count ended chats older than $days days will be permanently deleted.';
  }

  @override
  String ng_h1se_hk_prune_confirm_skipped(int skipped) {
    return '$skipped active chats will be skipped.';
  }

  @override
  String ng_h1se_hk_prune_done(int count) {
    return 'Pruned $count chats.';
  }

  @override
  String get ng_h1se_hk_import => 'Import chats (JSON)';

  @override
  String get ng_h1se_hk_import_subtitle =>
      'Restore exported session JSON files into this profile';

  @override
  String ng_h1se_hk_import_done(int imported, int skipped) {
    return 'Imported $imported chats ($skipped skipped).';
  }

  @override
  String get ng_h1se_hk_import_invalid =>
      'That file is not a valid session JSON export.';

  @override
  String get ng_h1se_hk_export_chat => 'Export chat as JSON';

  @override
  String get ng_h1se_hk_export_saved => 'Chat exported as JSON.';

  @override
  String get ng_h1se_hk_chats_section => 'Chats';

  @override
  String get ng_h1se_hk_select_all => 'Select all';

  @override
  String get ng_h1se_hk_clear_selection => 'Clear';

  @override
  String ng_h1se_hk_delete_selected(int count) {
    return 'Delete selected ($count)';
  }

  @override
  String ng_h1se_hk_bulk_confirm_title(int count) {
    return 'Delete $count chats?';
  }

  @override
  String ng_h1se_hk_bulk_confirm_body(int count) {
    return '$count selected chats will be permanently deleted.';
  }

  @override
  String ng_h1se_hk_bulk_deleted(int count) {
    return 'Deleted $count chats.';
  }

  @override
  String ng_h1se_hk_bulk_deleted_with_skipped(int deleted, int skipped) {
    return 'Deleted $deleted chats ($skipped active skipped).';
  }

  @override
  String get ng_h1se_hk_unavailable => 'Session housekeeping unavailable';

  @override
  String get ng_h1se_hk_unavailable_body =>
      'This Hermes server does not support session housekeeping endpoints.';

  @override
  String get ng_h1se_hk_load_failed =>
      'Could not load session housekeeping data';

  @override
  String get ng_h1se_undo_last_turn => 'Undo last turn';

  @override
  String ng_h1se_undo_done(int count) {
    return 'Undid last turn ($count messages removed).';
  }

  @override
  String get ng_h1se_undo_nothing => 'Nothing to undo.';

  @override
  String get ng_h1se_undo_usage =>
      'Usage: /undo [N] (positive whole number of turns).';

  @override
  String get ng_h1se_undo_busy_running =>
      'Stop the current reply first, then undo.';

  @override
  String get ng_h1se_undo_busy_compressing =>
      'A /compress is running; try undo when it finishes.';

  @override
  String get ng_h1se_queue_held_banner => 'Queue held after Stop';

  @override
  String ng_h1se_queue_held_count(int count) {
    return 'Queue held after Stop ($count waiting)';
  }

  @override
  String get ng_h1se_queue_resume => 'Resume queue';

  @override
  String get ng_h1se_queue_resumed => 'Queue resumed.';

  @override
  String get ng_h1se_queue_held_subtitle =>
      'Queued messages stay paused until you resume or send a new message.';

  @override
  String get ng_h1tt_show_all => 'Show all';

  @override
  String ng_h1tt_show_all_with_size(String size) {
    return 'Show all ($size)';
  }

  @override
  String get ng_h1tt_loading_full_message => 'Loading full message…';

  @override
  String get ng_h1tt_full_message_failed => 'Could not load full message';

  @override
  String get ng_h1tt_retry => 'Retry';

  @override
  String get ng_h1tt_load_more_prompts => 'Load more prompts';

  @override
  String get ng_h1tt_viewing_earlier_history => 'Viewing earlier history';

  @override
  String get ng_h1tt_jump_to_latest => 'Jump to latest';

  @override
  String get ng_h1tt_jump_to_bottom => 'Jump to bottom';

  @override
  String ng_h1tt_timeline_count(int loaded, int total) {
    return '$loaded of $total prompts';
  }

  @override
  String get ng_h1tt_timeline_loading_page => 'Jumping to prompt…';

  @override
  String get ng_h1tt_timeline_jump_failed =>
      'Could not load that part of the transcript';

  @override
  String ng_h1tt_sticky_prompt_label(String preview) {
    return 'Jump to prompt: $preview';
  }

  @override
  String get ng_h1tt_timeline_rail_label => 'Conversation timeline';

  @override
  String ng_h1tt_timeline_marker_label(int index, int total, String preview) {
    return 'Prompt $index of $total: $preview';
  }

  @override
  String ng_h1tt_timeline_position(int index, int total) {
    return '$index / $total';
  }

  @override
  String get ng_h1pa_search_hint => 'Search commands or paste a session ID';

  @override
  String ng_h1pa_cache_warm(String time) {
    return 'Prompt cache warm: $time';
  }

  @override
  String get ng_h1pa_cache_cold => 'Prompt cache cold';

  @override
  String ng_h1pa_turn_time(String time) {
    return 'Turn: $time';
  }

  @override
  String ng_h1ad_mcp_remove_server_title(String name) {
    return 'Remove $name?';
  }

  @override
  String ng_h1ad_mcp_remove_server_body(String name) {
    return 'This removes $name from this profile\'s MCP servers.';
  }

  @override
  String get ng_h1ad_mcp_sign_in => 'Sign in';

  @override
  String ng_h1ad_mcp_oauth_title(String name) {
    return 'Sign in to $name';
  }

  @override
  String get ng_h1ad_mcp_oauth_starting => 'Starting OAuth sign-in...';

  @override
  String get ng_h1ad_mcp_oauth_waiting =>
      'Finish signing in using your browser, then return here.';

  @override
  String get ng_h1ad_mcp_oauth_open_browser => 'Open in browser';

  @override
  String get ng_h1ad_mcp_oauth_browser_failed =>
      'Could not open the browser automatically. Open this link manually:';

  @override
  String ng_h1ad_mcp_oauth_approved(String name) {
    return 'Signed in to $name.';
  }

  @override
  String ng_h1ad_mcp_oauth_approved_tools(String name, int count) {
    return 'Signed in to $name ($count tools available).';
  }

  @override
  String ng_h1ad_mcp_oauth_failed(String error) {
    return 'Sign-in failed: $error';
  }

  @override
  String get ng_h1ad_mcp_oauth_timeout =>
      'Timed out waiting for browser authorisation.';

  @override
  String get ng_h1ad_mcp_oauth_cancelled => 'Sign-in cancelled.';

  @override
  String get ng_h1ad_mcp_tool_filter => 'Tool filter';

  @override
  String ng_h1ad_mcp_tool_filter_title(String name) {
    return 'Tool filter for $name';
  }

  @override
  String get ng_h1ad_mcp_filter_mode => 'Filter mode';

  @override
  String get ng_h1ad_mcp_filter_all => 'All tools';

  @override
  String get ng_h1ad_mcp_filter_include => 'Include only listed tools';

  @override
  String get ng_h1ad_mcp_filter_exclude => 'Exclude listed tools';

  @override
  String get ng_h1ad_mcp_filter_names_label =>
      'Tool names (one per line or comma-separated)';

  @override
  String get ng_h1ad_mcp_filter_load_tools => 'Load server tools';

  @override
  String ng_h1ad_mcp_filter_summary_include(int count) {
    return 'Include: $count';
  }

  @override
  String ng_h1ad_mcp_filter_summary_exclude(int count) {
    return 'Exclude: $count';
  }

  @override
  String ng_h1ad_mcp_plugin_badge(String plugin) {
    return 'Plugin: $plugin';
  }

  @override
  String get ng_h1ad_mcp_oauth_badge => 'OAuth';

  @override
  String get ng_h1ad_mcp_error_not_removed => 'The server was not removed.';

  @override
  String get ng_h1ad_mcp_error_oauth_missing =>
      'The gateway did not return an OAuth flow.';

  @override
  String get ng_h1ad_mcp_error_invalid_auth_url =>
      'The gateway returned an invalid authorisation URL.';

  @override
  String get ng_h1ad_mcp_error_filter_not_saved =>
      'The tool filter was not saved.';

  @override
  String get ng_h1ad_ts_api_keys => 'API keys';

  @override
  String get ng_h1ad_ts_api_keys_note =>
      'Keys are write-only and are never read back into the app.';

  @override
  String get ng_h1ad_ts_key_set => 'Configured';

  @override
  String get ng_h1ad_ts_key_not_set => 'Not set';

  @override
  String get ng_h1ad_ts_key_hint_replace => 'Enter new value to replace';

  @override
  String get ng_h1ad_ts_key_hint_enter => 'Enter API key';

  @override
  String get ng_h1ad_ts_save_keys => 'Save API keys';

  @override
  String get ng_h1ad_ts_keys_saved => 'API keys saved.';

  @override
  String get ng_h1ad_ts_model_section => 'Model';

  @override
  String get ng_h1ad_ts_model_label => 'Generation model';

  @override
  String get ng_h1ad_ts_model_saved => 'Model updated.';

  @override
  String get ng_h1ad_ts_error_enter_key => 'Enter at least one API key.';

  @override
  String get ng_h1ad_ts_error_toggle_failed =>
      'The toolset could not be updated.';

  @override
  String get ng_h1ad_ts_error_keys_not_saved => 'The API keys were not saved.';

  @override
  String get ng_h1ad_ts_error_choose_model => 'Choose a model.';

  @override
  String get ng_h1ad_ts_error_model_not_saved => 'The model was not saved.';

  @override
  String get ng_h1ad_hub_check_updates => 'Check for updates';

  @override
  String get ng_h1ad_hub_checking_updates => 'Checking for updates...';

  @override
  String ng_h1ad_hub_updates_available(int count) {
    return '$count skill updates available';
  }

  @override
  String get ng_h1ad_hub_no_updates => 'All hub skills are up to date.';

  @override
  String get ng_h1ad_hub_update_badge => 'Update available';

  @override
  String get ng_h1ad_hub_section_title => 'Skills Hub';

  @override
  String get ng_h1ad_hub_tab_official => 'Official catalogue';

  @override
  String get ng_h1ad_hub_tab_search => 'Search hub';

  @override
  String get ng_h1ad_hub_source_label => 'Source';

  @override
  String get ng_h1ad_hub_source_all => 'All sources';

  @override
  String ng_h1ad_hub_source_rate_limited(String label) {
    return '$label (rate limited)';
  }

  @override
  String get ng_h1ad_hub_search_label => 'Search skills';

  @override
  String get ng_h1ad_hub_search_button => 'Search';

  @override
  String get ng_h1ad_hub_featured => 'Featured';

  @override
  String get ng_h1ad_hub_no_results => 'No matching skills found.';

  @override
  String get ng_h1ad_hub_empty_official => 'No official optional skills found.';

  @override
  String ng_h1ad_hub_timed_out(String sources) {
    return 'Some sources timed out: $sources';
  }

  @override
  String get ng_h1ad_hub_preview => 'Preview';

  @override
  String get ng_h1ad_hub_preview_loading => 'Loading skill preview...';

  @override
  String ng_h1ad_hub_preview_files(int count) {
    return 'Files ($count)';
  }

  @override
  String get ng_h1ad_hub_preview_empty_md =>
      'This skill has no SKILL.md content.';

  @override
  String get ng_h1ad_hub_installed => 'Installed';

  @override
  String ng_h1ad_hub_uninstall_title(String name) {
    return 'Uninstall $name?';
  }

  @override
  String ng_h1ad_hub_uninstall_body(String name) {
    return 'This removes the hub skill $name from this profile.';
  }

  @override
  String get ng_h1ad_hub_uninstall => 'Uninstall';

  @override
  String get ng_h1ad_hub_error_preview_missing =>
      'The skill preview was not returned.';

  @override
  String get ng_h1ad_mcp_edit_config => 'Edit configuration';

  @override
  String get ng_h1ad_mcp_config_title => 'MCP configuration';

  @override
  String get ng_h1ad_mcp_config_hint =>
      'Edits the mcp_servers section of config.yaml. Plugin-provided servers are managed separately.';

  @override
  String get ng_h1ad_mcp_config_loading => 'Loading configuration...';

  @override
  String get ng_h1ad_mcp_config_save => 'Save';

  @override
  String get ng_h1ad_mcp_config_saving => 'Saving...';

  @override
  String get ng_h1ad_mcp_config_discard_title => 'Discard unsaved changes?';

  @override
  String get ng_h1ad_mcp_config_discard_body =>
      'Your edits to the MCP configuration have not been saved.';

  @override
  String get ng_h1ad_mcp_config_keep_editing => 'Keep editing';

  @override
  String get ng_h1ad_mcp_config_discard => 'Discard';

  @override
  String ng_h1ad_mcp_config_parse_error(int line, int column, String error) {
    return 'Invalid JSON at line $line, column $column: $error';
  }

  @override
  String get ng_h1ad_mcp_config_root_object =>
      'Configuration must be a JSON object.';

  @override
  String get ng_h1ad_mcp_config_wrap_server =>
      'Wrap the server entry under mcpServers with a server name.';

  @override
  String get ng_h1ad_mcp_config_wrapper_object =>
      'mcpServers must be a JSON object mapping server names to configurations.';

  @override
  String get ng_h1ad_mcp_config_entry_name_empty =>
      'Each MCP server must have a non-empty name.';

  @override
  String ng_h1ad_mcp_config_entry_object(String name) {
    return 'Server \'$name\' must be a JSON object.';
  }

  @override
  String ng_h1ad_mcp_config_redacted_notice(String fields) {
    return 'Some credential values were redacted on load ($fields). Replace each redacted value with the real secret or an environment variable reference before saving.';
  }

  @override
  String ng_h1ad_mcp_config_redacted_refuse(String fields) {
    return 'Cannot save redacted credential values ($fields). Replace them with the real secret or an environment variable reference.';
  }

  @override
  String get ng_h1ad_mcp_error_config_not_saved =>
      'The MCP configuration was not saved.';

  @override
  String get ng_h1ad_mcp_error_redacted_credentials =>
      'Cannot save redacted credential values. Replace them with the real secret or an environment variable reference.';

  @override
  String get ng_h1ad_skill_new => 'New skill';

  @override
  String get ng_h1ad_skill_create_title => 'New skill';

  @override
  String get ng_h1ad_skill_create_hint =>
      'Creates a local SKILL.md for this profile.';

  @override
  String get ng_h1ad_skill_name_label => 'Name';

  @override
  String get ng_h1ad_skill_name_hint => 'my-skill';

  @override
  String get ng_h1ad_skill_category_label => 'Category (optional)';

  @override
  String get ng_h1ad_skill_category_hint => 'devops';

  @override
  String get ng_h1ad_skill_description_label => 'Description';

  @override
  String get ng_h1ad_skill_description_helper =>
      'Short trigger sentence (60-character default index budget, up to 1024 characters).';

  @override
  String get ng_h1ad_skill_body_label => 'Instructions (SKILL.md body)';

  @override
  String get ng_h1ad_skill_create_button => 'Create skill';

  @override
  String get ng_h1ad_skill_creating => 'Creating...';

  @override
  String get ng_h1ad_skill_discard_title => 'Discard new skill?';

  @override
  String get ng_h1ad_skill_discard_body =>
      'Your draft skill has not been created.';

  @override
  String get ng_h1ad_skill_err_name_required => 'Skill name is required.';

  @override
  String ng_h1ad_skill_err_name_too_long(int max) {
    return 'Skill name must be at most $max characters.';
  }

  @override
  String get ng_h1ad_skill_err_name_invalid =>
      'Use lowercase letters, numbers, hyphens, dots and underscores, starting with a letter or number.';

  @override
  String ng_h1ad_skill_err_category_too_long(int max) {
    return 'Category must be at most $max characters.';
  }

  @override
  String get ng_h1ad_skill_err_category_invalid =>
      'Category must be a single name using lowercase letters, numbers, hyphens, dots and underscores.';

  @override
  String get ng_h1ad_skill_err_description_required =>
      'Description is required.';

  @override
  String ng_h1ad_skill_err_description_too_long(int max) {
    return 'Description must be at most $max characters.';
  }

  @override
  String get ng_h1ad_skill_err_body_required =>
      'Skill instructions are required.';

  @override
  String ng_h1ad_skill_err_content_too_long(int max) {
    return 'SKILL.md content exceeds $max characters.';
  }

  @override
  String get ng_h1ad_skill_error_not_created => 'The skill was not created.';

  @override
  String ng_h1cr_remove_reference(String label) {
    return 'Remove $label';
  }

  @override
  String get ng_h1cr_mention_session_meta => 'Link a past chat';

  @override
  String get ng_h1cr_no_matching_sessions => 'No matching chats';

  @override
  String get ng_h1cr_untitled_chat => 'Untitled chat';

  @override
  String get ng_h1cr_add_to_chat => 'Add to chat';

  @override
  String get ng_h1ev_restoring_history => 'Restoring chat history…';

  @override
  String get ng_h1ev_restore_history_failed =>
      'Couldn\'t restore chat history.';

  @override
  String get ng_h1vs_streaming_dictation_live => 'Live transcription';

  @override
  String get ng_h1vs_streaming_tts_speaking => 'Speaking live';

  @override
  String get ng_h1vs_stop_speaking => 'Stop speaking';

  @override
  String get ng_h1ba_annotate_button => 'Annotate';

  @override
  String get ng_h1ba_annotate_stop => 'Stop annotating';

  @override
  String get ng_h1ba_annotate_banner_hint =>
      'Tap an element or drag a box to pin it';

  @override
  String ng_h1ba_annotate_add_to_chat(int count) {
    return 'Add to chat ($count)';
  }

  @override
  String ng_h1ba_annotate_pin_area(int width, int height) {
    return 'Area ($width×$height)';
  }

  @override
  String ng_h1ba_annotate_remove_pin(int number) {
    return 'Remove pin $number';
  }

  @override
  String ng_h1ba_annotate_pin_dialog_title(int number) {
    return 'Pin $number';
  }

  @override
  String get ng_h1ba_annotate_note_hint => 'Add a comment for Hermes…';

  @override
  String get ng_h1ba_annotate_save_note => 'Save';

  @override
  String ng_h1ba_annotate_cap_reached(int max) {
    return 'Pin limit reached ($max)';
  }

  @override
  String get ng_h1ba_annotate_no_screenshot_platform =>
      'No screenshot on this platform';

  @override
  String get ng_h1ba_annotate_no_screenshot_secret =>
      'Screenshot skipped (sensitive field)';

  @override
  String get ng_h1ba_annotate_no_screenshot_failed => 'Screenshot unavailable';

  @override
  String get ng_h1ba_annotate_added_to_chat => 'Added to chat draft';

  @override
  String get ng_h1ba_annotate_failed => 'Could not start annotate mode';

  @override
  String get ng_h1ba_annotate_done => 'Done';

  @override
  String get ng_h1ba_annotate_no_screenshot_zoom =>
      'Screenshot skipped (page zoom or viewport mismatch)';

  @override
  String get ng_h1mg_wa_setup_title => 'Link WhatsApp by QR';

  @override
  String get ng_h1mg_wa_setup_subtitle =>
      'Pair WhatsApp with a QR code on this profile';

  @override
  String get ng_h1mg_wa_mode_label => 'WhatsApp mode';

  @override
  String get ng_h1mg_wa_mode_bot => 'Dedicated bot';

  @override
  String get ng_h1mg_wa_mode_self_chat => 'Self-chat';

  @override
  String get ng_h1mg_wa_allowed_users_label =>
      'Allowed phone numbers (optional, comma-separated)';

  @override
  String get ng_h1mg_wa_reset_session => 'Replace existing WhatsApp session';

  @override
  String get ng_h1mg_wa_start => 'Start QR pairing';

  @override
  String get ng_h1mg_wa_cancel => 'Cancel pairing';

  @override
  String get ng_h1mg_wa_starting => 'Starting WhatsApp pairing…';

  @override
  String get ng_h1mg_wa_installing => 'Installing WhatsApp bridge…';

  @override
  String get ng_h1mg_wa_scan_hint =>
      'Open WhatsApp on your phone, tap Linked Devices, and scan this code.';

  @override
  String get ng_h1mg_wa_qr_semantics => 'WhatsApp pairing QR code';

  @override
  String get ng_h1mg_wa_connected => 'WhatsApp linked';

  @override
  String ng_h1mg_wa_linked_account(String account) {
    return 'Linked account: $account';
  }

  @override
  String get ng_h1mg_wa_apply => 'Save and enable WhatsApp';

  @override
  String get ng_h1mg_wa_expired =>
      'This WhatsApp QR code expired. Start a new pairing to try again.';

  @override
  String get ng_h1mg_wa_start_again => 'Start again';

  @override
  String get ng_h1mg_wa_busy =>
      'Another WhatsApp setup is active or WhatsApp is currently in use.';

  @override
  String get ng_h1mg_wa_not_ready =>
      'WhatsApp is still finishing pairing. Wait a moment and try saving again.';

  @override
  String get ng_h1mg_wa_failed =>
      'WhatsApp pairing failed. Start a new pairing to try again.';

  @override
  String get ng_h1mg_wa_saved_restarting =>
      'WhatsApp saved and enabled. Gateway restart requested.';

  @override
  String get ng_h1mg_wa_saved_restart_required =>
      'WhatsApp saved and enabled. A gateway restart is still required.';

  @override
  String get ng_h1mg_wa_cancelled => 'WhatsApp pairing cancelled.';

  @override
  String get ng_h1mg_wa_poll_retrying =>
      'Still waiting for WhatsApp. Retrying…';

  @override
  String get ng_h1mg_wa_close => 'Close';

  @override
  String get ng_h1mg_room_members_range_note => 'Rooms hold 2 to 6 members.';

  @override
  String get ng_h1mg_room_members_max_reached =>
      'Maximum of 6 members selected.';

  @override
  String get ng_h1mg_room_pending_actions_title => 'Pending room actions';

  @override
  String ng_h1mg_room_approval_prompt(String name) {
    return '$name needs approval';
  }

  @override
  String get ng_h1mg_room_approval_action_label => 'Action';

  @override
  String get ng_h1mg_room_approval_command_label => 'Command';

  @override
  String get ng_h1mg_room_approval_details_missing =>
      'Approval details are incomplete. Refresh before allowing.';

  @override
  String get ng_h1mg_room_approval_allow_once => 'Allow once';

  @override
  String get ng_h1mg_room_approval_deny => 'Deny';

  @override
  String get ng_h1mg_room_approval_blocks_send =>
      'Resolve pending approval before sending a new message.';

  @override
  String ng_h1mg_room_retry_prompt(String name) {
    return '$name needs confirmation to retry';
  }

  @override
  String get ng_h1mg_room_retry_action => 'Retry';

  @override
  String ng_h1mg_room_discard_prompt(String name) {
    return '$name has an uncertain turn';
  }

  @override
  String get ng_h1mg_room_discard_action => 'Discard';

  @override
  String get ng_h1mg_room_discard_confirm_title => 'Discard uncertain turn?';

  @override
  String ng_h1mg_room_discard_confirm_body(String name) {
    return 'The turn for $name may already have started. Discarding clears it from this room.';
  }

  @override
  String ng_h1mg_room_continue_paused(int count) {
    return 'Paused after $count messages';
  }

  @override
  String get ng_h1mg_room_continue_action => 'Continue';

  @override
  String get ng_h1mg_room_continued_notice => 'Discussion continued';

  @override
  String get ng_h1mg_room_attach_file => 'Attach file';

  @override
  String get ng_h1mg_room_uploading_attachment => 'Uploading attachment…';

  @override
  String get ng_h1mg_room_attachment_too_large =>
      'Attachment exceeds the 15 MB limit.';

  @override
  String get ng_h1mg_room_attachment_limit_reached =>
      'Up to 8 attachments per message.';

  @override
  String get ng_h1mg_room_attachment_upload_failed =>
      'Couldn’t upload attachment.';

  @override
  String ng_h1mg_room_attachment_download(String name) {
    return 'Download $name';
  }

  @override
  String ng_h1mg_room_attachment_saved(String name) {
    return 'Saved $name.';
  }

  @override
  String get ng_h1mg_room_attachment_download_failed =>
      'Couldn’t download attachment.';

  @override
  String ng_h1mg_room_remove_attachment(String name) {
    return 'Remove $name';
  }

  @override
  String ng_h1mg_room_action_failed(String detail) {
    return 'Room action failed: $detail';
  }

  @override
  String get ng_h1mg_room_disbanded_notice =>
      'This room has been disbanded and is read-only.';

  @override
  String get ng_h1mg_channel_test_action => 'Test connection';

  @override
  String get ng_h1mg_channel_testing => 'Testing…';

  @override
  String get ng_h1mg_channel_test_unsupported =>
      'Connection test isn’t supported on this gateway.';

  @override
  String get ng_h1mg_channel_test_failed => 'Couldn’t test connection.';

  @override
  String get ng_h1mg_channel_relay_managed_badge => 'Shared-bot Relay';

  @override
  String get ng_h1mg_catalog_section_title => 'Available messaging platforms';

  @override
  String get ng_h1mg_catalog_badge_official => 'Official';

  @override
  String get ng_h1mg_catalog_badge_verified => 'Verified';

  @override
  String get ng_h1mg_catalog_disclosure_label => 'Note';

  @override
  String get ng_h1mg_catalog_install_action => 'Install';

  @override
  String get ng_h1mg_catalog_installing => 'Installing…';

  @override
  String ng_h1mg_catalog_install_confirm_title(String title) {
    return 'Install $title?';
  }

  @override
  String ng_h1mg_catalog_install_confirm_body(String title, String scope) {
    return 'Install and enable the $title messaging plugin on $scope?';
  }

  @override
  String ng_h1mg_catalog_blocked_command(String command) {
    return 'Install from terminal: $command';
  }

  @override
  String ng_h1mg_catalog_installed_success(String title) {
    return '$title installed and enabled.';
  }

  @override
  String ng_h1mg_catalog_install_failed(String title) {
    return 'Couldn’t install $title.';
  }

  @override
  String get ng_h1mg_relay_section_title => 'Messaging Relay';

  @override
  String get ng_h1mg_relay_section_subtitle =>
      'Link chat accounts to this gateway’s shared bot.';

  @override
  String get ng_h1mg_relay_not_ready =>
      'Messaging Relay isn’t ready yet. Make sure the gateway is running and try again.';

  @override
  String get ng_h1mg_relay_not_configured =>
      'No shared-bot relay platforms are active on this instance.';

  @override
  String get ng_h1mg_relay_portal_managed =>
      'Accounts for this agent are linked from Nous Portal.';

  @override
  String get ng_h1mg_relay_open_portal => 'Open Portal';

  @override
  String get ng_h1mg_relay_linked_accounts => 'Linked accounts';

  @override
  String get ng_h1mg_relay_no_linked_accounts => 'No accounts linked yet.';

  @override
  String ng_h1mg_relay_link_action(String platform) {
    return 'Link $platform';
  }

  @override
  String ng_h1mg_relay_link_another(String platform) {
    return 'Link another $platform';
  }

  @override
  String get ng_h1mg_relay_send_command_hint =>
      'Send this one-time command to the shared bot:';

  @override
  String get ng_h1mg_relay_copy_command => 'Copy command';

  @override
  String get ng_h1mg_relay_copied => 'Command copied.';

  @override
  String get ng_h1mg_relay_open_bot => 'Open shared bot';

  @override
  String ng_h1mg_relay_qr_semantics(String platform) {
    return 'QR code to open the shared bot for $platform';
  }

  @override
  String get ng_h1mg_relay_waiting => 'Waiting for link confirmation…';

  @override
  String ng_h1mg_relay_linked_success(String platform) {
    return '$platform account linked.';
  }

  @override
  String get ng_h1mg_relay_link_expired =>
      'Link code expired. Start again to get a new code.';

  @override
  String get ng_h1mg_relay_link_refused => 'Link request was refused.';

  @override
  String ng_h1mg_relay_link_no_new_account(String platform) {
    return 'No new $platform account was linked.';
  }

  @override
  String get ng_h1mg_relay_cancel_link => 'Cancel linking';

  @override
  String get ng_h1mg_relay_unlink_action => 'Unlink';

  @override
  String get ng_h1mg_relay_unlink_confirm_title => 'Unlink account?';

  @override
  String ng_h1mg_relay_unlink_confirm_body(String account, String platform) {
    return 'Remove $account from $platform? It will stop reaching this agent until linked again.';
  }

  @override
  String get ng_h1mg_relay_unlinked_success => 'Account unlinked.';

  @override
  String get ng_h1mg_relay_open_url_failed => 'Couldn’t open link in browser.';

  @override
  String get ng_h1mg_relay_request_failed => 'Couldn’t complete relay action.';

  @override
  String get ng_h1cp_cloud_machines_title => 'Cloud machines';

  @override
  String get ng_h1cp_cloud_refresh => 'Refresh';

  @override
  String get ng_h1cp_cloud_no_accounts =>
      'Sign Hermes in to Nous Portal to see your Cloud machines here.';

  @override
  String get ng_h1cp_cloud_no_machines => 'No Cloud machines in this team yet.';

  @override
  String get ng_h1cp_cloud_scope_required =>
      'This sign-in predates Hermes Cloud access. Sign in to Nous again to manage Cloud machines.';

  @override
  String get ng_h1cp_cloud_list_stale =>
      'Couldn\'t refresh the machine list. Showing the last cached list.';

  @override
  String get ng_h1cp_cloud_load_failed =>
      'Couldn\'t load Hermes Cloud machines.';

  @override
  String get ng_h1cp_cloud_status_running => 'Running';

  @override
  String get ng_h1cp_cloud_status_sleeping => 'Sleeping';

  @override
  String get ng_h1cp_cloud_status_starting => 'Starting';

  @override
  String get ng_h1cp_cloud_status_stopped => 'Stopped';

  @override
  String get ng_h1cp_cloud_status_error => 'Error';

  @override
  String get ng_h1cp_cloud_health_degraded => 'Degraded';

  @override
  String get ng_h1cp_cloud_health_unhealthy => 'Unhealthy';

  @override
  String get ng_h1cp_cloud_this_device => 'This device';

  @override
  String get ng_h1cp_cloud_this_device_desc =>
      'The gateway you are currently connected to.';

  @override
  String get ng_h1cp_cloud_missing => 'No longer in this team';

  @override
  String get ng_h1cp_cloud_disconnected => 'Disconnected';

  @override
  String get ng_h1cp_cloud_connect => 'Connect';

  @override
  String get ng_h1cp_cloud_start => 'Start';

  @override
  String get ng_h1cp_cloud_reconnect => 'Reconnect';

  @override
  String get ng_h1cp_cloud_start_confirm_title => 'Start Cloud machine?';

  @override
  String ng_h1cp_cloud_start_confirm_body(String name) {
    return 'Starting $name wakes it on Hermes Cloud and uses your Nous Cloud balance while it runs.';
  }

  @override
  String ng_h1cp_cloud_start_min_balance(String amount) {
    return 'Minimum required balance reported by the server: $amount.';
  }

  @override
  String ng_h1cp_cloud_started(String name) {
    return '$name is running.';
  }

  @override
  String ng_h1cp_cloud_starting_notice(String name) {
    return '$name is starting. Refresh shortly to connect once it is ready.';
  }

  @override
  String ng_h1cp_cloud_connected(String name) {
    return 'Saved and authorised $name.';
  }

  @override
  String ng_h1cp_cloud_reconnected(String name) {
    return 'Reconnected $name.';
  }

  @override
  String get ng_h1cp_cloud_err_insufficient_balance =>
      'Your balance is too low to start this machine. Add credits on Nous Portal and try again.';

  @override
  String ng_h1cp_cloud_err_insufficient_balance_min(String amount) {
    return 'Starting this machine requires a balance of at least $amount. Add credits on Nous Portal and try again.';
  }

  @override
  String get ng_h1cp_cloud_err_rate_limited =>
      'Too many requests to Hermes Cloud. Wait a moment and try again.';

  @override
  String ng_h1cp_cloud_err_rate_limited_wait(int seconds) {
    return 'Hermes Cloud is rate-limiting requests. Try again in $seconds s.';
  }

  @override
  String get ng_h1cp_cloud_err_signin_required =>
      'Your Nous Portal sign-in has expired. Sign in again on the gateway.';

  @override
  String get ng_h1cp_cloud_err_forbidden =>
      'Your account does not have permission to perform this action on this machine.';

  @override
  String get ng_h1cp_cloud_err_not_ready =>
      'This machine is not ready yet. Refresh the list and try again.';

  @override
  String get ng_h1cp_cloud_err_not_found =>
      'This machine is no longer in this team. Refresh the list.';

  @override
  String get ng_h1cp_cloud_err_busy =>
      'This machine is busy with another change. Try again shortly.';

  @override
  String get ng_h1cp_cloud_err_unreachable =>
      'Could not reach Nous Portal. Check the gateway connection and try again.';

  @override
  String get ng_h1cp_billing_usage_title => 'Usage';

  @override
  String get ng_h1cp_billing_usage_plan => 'Plan';

  @override
  String get ng_h1cp_billing_usage_topup => 'Top-up';

  @override
  String ng_h1cp_billing_usage_bar_summary(
    String remaining,
    String total,
    String spent,
  ) {
    return '$remaining remaining of $total ($spent spent)';
  }

  @override
  String ng_h1cp_billing_usage_pct_used(int pct) {
    return '$pct% used';
  }

  @override
  String ng_h1cp_billing_usage_total_spendable(String amount) {
    return 'Total spendable: $amount';
  }

  @override
  String ng_h1cp_billing_usage_renews(String when) {
    return 'Renews $when';
  }

  @override
  String get ng_h1cp_billing_usage_load => 'Check usage';

  @override
  String get ng_h1cp_billing_usage_refresh => 'Refresh usage';

  @override
  String get ng_h1cp_billing_step_up_title => 'Approve remote spending';

  @override
  String get ng_h1cp_billing_step_up_needed =>
      'This action needs billing approval on Nous Portal before it can run.';

  @override
  String get ng_h1cp_billing_step_up_start => 'Approve in browser';

  @override
  String get ng_h1cp_billing_step_up_waiting =>
      'Waiting for verification code from the gateway…';

  @override
  String ng_h1cp_billing_step_up_enter_code(String code) {
    return 'Open Nous Portal and enter code $code to approve billing access.';
  }

  @override
  String get ng_h1cp_billing_step_up_open => 'Open approval page';

  @override
  String get ng_h1cp_billing_step_up_copy_code => 'Copy code';

  @override
  String get ng_h1cp_billing_step_up_code_copied => 'Verification code copied.';

  @override
  String get ng_h1cp_billing_step_up_cancel => 'Cancel approval';

  @override
  String get ng_h1cp_billing_step_up_granted =>
      'Remote spending approved. You can now retry your change.';

  @override
  String get ng_h1cp_billing_step_up_denied =>
      'Remote spending approval was not granted. Make sure you are an admin and allow remote spending in Nous Portal.';

  @override
  String get ng_h1cp_billing_step_up_expired =>
      'The approval code expired before it was confirmed. Start approval again.';

  @override
  String get ng_h1cp_billing_step_up_cancelled =>
      'Remote spending approval was cancelled.';

  @override
  String get ng_h1cp_billing_step_up_unsupported =>
      'This gateway does not support in-app billing approval. Manage billing on Nous Portal.';

  @override
  String get ng_h1cp_billing_upgrade_ready =>
      'This upgrade charges your card immediately. Review the amount before confirming.';

  @override
  String get ng_h1cp_billing_upgrade_action => 'Upgrade plan now';

  @override
  String get ng_h1cp_billing_upgrade_confirm_title => 'Confirm plan upgrade';

  @override
  String ng_h1cp_billing_upgrade_confirm_amount(
    String plan,
    String price,
    String amount,
  ) {
    return 'Upgrade to $plan ($price/month) and charge $amount now to your card on file?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_prorated(String plan, String price) {
    return 'Upgrade to $plan ($price/month) and charge the prorated amount now to your card on file?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_amount_no_price(
    String plan,
    String amount,
  ) {
    return 'Upgrade to $plan and charge $amount now to your card on file?';
  }

  @override
  String ng_h1cp_billing_upgrade_confirm_prorated_no_price(String plan) {
    return 'Upgrade to $plan and charge the prorated amount now to your card on file?';
  }

  @override
  String ng_h1cp_billing_upgrade_credits_delta(String delta) {
    return 'Monthly credits change: $delta';
  }

  @override
  String ng_h1cp_billing_upgrade_done(String plan) {
    return 'Upgraded to $plan.';
  }

  @override
  String ng_h1cp_billing_upgrade_already(String plan) {
    return 'Already on $plan.';
  }

  @override
  String get ng_h1cp_billing_upgrade_requires_action =>
      'Additional payment confirmation is required in your browser to finish upgrading.';

  @override
  String get ng_h1cp_billing_upgrade_open_recovery =>
      'Complete confirmation in browser';

  @override
  String get ng_h1cp_billing_upgrade_payment_failed =>
      'The upgrade payment failed. Update your payment method on Nous Portal and try again.';

  @override
  String get ng_h1cp_billing_upgrade_unknown =>
      'The upgrade status could not be confirmed. Refresh status before retrying so you are not charged twice.';

  @override
  String get ng_h1cp_billing_upgrade_retry => 'Retry same upgrade';

  @override
  String get ng_h1cp_billing_upgrade_retry_body =>
      'Retry the same upgrade request using the same idempotency key? This does not start a second upgrade.';

  @override
  String get ng_h1cp_billing_upgrade_unsupported =>
      'This gateway does not support in-app plan upgrades. Upgrade on Nous Portal.';

  @override
  String ng_h1cp_billing_pending_cancel(String plan, String when) {
    return 'Your $plan plan is set to cancel on $when.';
  }

  @override
  String ng_h1cp_billing_pending_downgrade(String plan, String when) {
    return 'Your plan is scheduled to switch to $plan on $when.';
  }

  @override
  String get ng_h1cp_billing_resume_action => 'Resume subscription';

  @override
  String get ng_h1cp_billing_keep_plan_action => 'Keep current plan';

  @override
  String get ng_h1cp_billing_resume_confirm_title => 'Resume subscription?';

  @override
  String ng_h1cp_billing_resume_confirm_price(String plan, String price) {
    return 'Cancel the scheduled change and keep $plan ($price/month) renewing automatically?';
  }

  @override
  String ng_h1cp_billing_resume_confirm(String plan) {
    return 'Cancel the scheduled change and keep $plan renewing automatically?';
  }

  @override
  String get ng_h1cp_billing_resume_done =>
      'Subscription resumed. Your current plan remains active.';

  @override
  String get ng_h1cp_billing_auth_expired =>
      'Your Nous Portal billing session has expired or been revoked. Reconnect on Nous Portal and refresh.';

  @override
  String get ng_h1cp_billing_open_portal => 'Open Nous Portal';

  @override
  String get ng_h1cp_billing_recheck_status => 'Refresh status';

  @override
  String get ng_h1xm_peer_bots_section => 'Bots on other gateways';

  @override
  String get ng_h1xm_peer_bots_hint =>
      'Pick a saved gateway to discover peer bots for this room. Your active chat connection stays untouched.';

  @override
  String get ng_h1xm_peer_gateway_label => 'Peer gateway';

  @override
  String get ng_h1xm_peer_discover_action => 'Discover peer bots';

  @override
  String get ng_h1xm_peer_discovering => 'Checking peer gateway capabilities…';

  @override
  String ng_h1xm_peer_discover_failed(String gateway, String reason) {
    return 'Could not check $gateway: $reason';
  }

  @override
  String ng_h1xm_peer_no_bots(String gateway) {
    return 'No bots found on $gateway.';
  }

  @override
  String get ng_h1xm_peer_ready_badge => 'Ready';

  @override
  String ng_h1xm_peer_setup_needed(String gateway, String reason) {
    return '$gateway cannot lend this bot yet: $reason';
  }

  @override
  String get ng_h1xm_peer_setup_api_server =>
      'Turn on its API server (gateway.platforms.api_server) and restart Hermes there.';

  @override
  String get ng_h1xm_peer_setup_run_storage =>
      'Ensure Hermes can write durable run records on that computer and restart it.';

  @override
  String get ng_h1xm_peer_setup_room_key =>
      'Ensure Hermes can create its RoomLink grant key on that computer.';

  @override
  String get ng_h1xm_peer_setup_approvals =>
      'Enable manual or smart command approvals (approvals.mode) on that computer.';

  @override
  String get ng_h1xm_peer_setup_address =>
      'Set a reachable HTTPS or loopback gateway.room_link_url on that computer.';

  @override
  String get ng_h1xm_peer_setup_background =>
      'Run a persistent gateway there (hermes gateway run or service).';

  @override
  String get ng_h1xm_peer_setup_update =>
      'Update Hermes on that computer and check again.';

  @override
  String get ng_h1xm_peer_setup_generic =>
      'Update Hermes there, enable its API server with gateway.room_link_url, and keep approvals on.';

  @override
  String get ng_h1xm_peer_grant_confirm_title =>
      'Authorize cross-machine room grant?';

  @override
  String ng_h1xm_peer_grant_confirm_body(String home, String targets) {
    return 'Mint room-scoped RoomLink grants on the selected peer gateways and register them on $home: $targets';
  }

  @override
  String get ng_h1xm_peer_grant_confirm_action => 'Authorize & seat';

  @override
  String ng_h1xm_peer_created_unjoined(String names) {
    return 'Room created, but $names did not finish joining yet. Use Rejoin in the room.';
  }

  @override
  String ng_h1xm_room_authority_line(String gateway, String epoch) {
    return 'Authority: $gateway · epoch $epoch';
  }

  @override
  String get ng_h1xm_peer_badge_ready => 'connected';

  @override
  String get ng_h1xm_peer_badge_missing => 'not joined';

  @override
  String get ng_h1xm_peer_badge_reauth => 'access expired';

  @override
  String get ng_h1xm_peer_badge_offline => 'offline';

  @override
  String get ng_h1xm_peer_join_section => 'Cross-machine members';

  @override
  String ng_h1xm_peer_status_missing(String name) {
    return '$name has not joined this room yet.';
  }

  @override
  String ng_h1xm_peer_status_reauth(String name) {
    return '$name’s access expired. Select its gateway and confirm to issue a fresh room grant.';
  }

  @override
  String ng_h1xm_peer_status_offline(String name) {
    return '$name’s gateway could not be reached. The next message will try again, or you can re-seat it.';
  }

  @override
  String get ng_h1xm_peer_rejoin_action => 'Rejoin peer';

  @override
  String ng_h1xm_peer_rejoin_select_gateway(String name) {
    return 'Select saved gateway for $name';
  }

  @override
  String get ng_h1xm_peer_rejoin_no_saved =>
      'Add and sign in to this member’s gateway first, then retry.';

  @override
  String ng_h1xm_peer_rejoin_failed(String name, String reason) {
    return 'Could not seat $name: $reason';
  }

  @override
  String ng_h1xm_peer_rejoin_success(String name) {
    return '$name joined the room.';
  }

  @override
  String ng_h1xm_peer_start_without_action(String name) {
    return 'Start new room without $name';
  }

  @override
  String ng_h1xm_peer_start_without_confirm_title(String name) {
    return 'Start new room without $name?';
  }

  @override
  String get ng_h1xm_peer_start_without_confirm_body =>
      'Creates a new room with the remaining members. The original room is disbanded only after every remaining peer joins and confirms stop and revocation. Earlier messages are not copied.';

  @override
  String get ng_h1xm_peer_start_without_confirm_button => 'Start new room';

  @override
  String get ng_h1xm_peer_start_without_kept =>
      'New room created, but the original room was kept because some members could not finish migrating.';

  @override
  String get ng_h1xm_room_authority_lost => 'Room ownership changed';

  @override
  String get ng_h1xm_room_authority_claimed => 'Room ownership claimed';

  @override
  String get ng_h1xm_bots_relay_action => 'Cross-gateway & deliveries';

  @override
  String get ng_h1xm_relay_sheet_title => 'Cross-gateway & deliveries';

  @override
  String get ng_h1xm_waits_title => 'Waiting on teammates';

  @override
  String get ng_h1xm_waits_empty => 'No unsettled teammate deliveries.';

  @override
  String get ng_h1xm_waits_queued => 'Queued';

  @override
  String get ng_h1xm_waits_claimed => 'Picked up';

  @override
  String get ng_h1xm_waits_working => 'Working on it';

  @override
  String get ng_h1xm_waits_approval => 'Waiting on you — approve or deny';

  @override
  String get ng_h1xm_waits_clarify => 'Waiting on you — answer its question';

  @override
  String ng_h1xm_waits_failed(String reason) {
    return 'Failed: $reason';
  }

  @override
  String get ng_h1xm_waits_unknown_outcome => 'Outcome unknown';

  @override
  String get ng_h1xm_waits_never_resent =>
      'Nothing here is ever resent automatically. An unknown outcome means the teammate may already have acted — open its chat before asking again.';

  @override
  String get ng_h1xm_waits_stale =>
      'Could not refresh — showing the last known state.';

  @override
  String get ng_h1xm_waits_open => 'Open';

  @override
  String get ng_h1xm_waits_dismiss => 'Dismiss';

  @override
  String get ng_h1xm_waits_unsupported =>
      'This gateway does not expose teammate delivery status.';

  @override
  String get ng_h1xm_dm_section => 'Cross-gateway bot DM';

  @override
  String get ng_h1xm_dm_target_bot => 'Target bot';

  @override
  String get ng_h1xm_dm_message_label => 'Message';

  @override
  String ng_h1xm_dm_message_hint(String sender) {
    return 'Send a direct message from @$sender to a bot on the selected peer gateway';
  }

  @override
  String get ng_h1xm_dm_send_action => 'Send cross-gateway DM';

  @override
  String get ng_h1xm_dm_confirm_title => 'Send cross-gateway bot DM?';

  @override
  String ng_h1xm_dm_confirm_body(
    String sender,
    String home,
    String target,
    String peer,
  ) {
    return 'Deliver this message from @$sender ($home) to @$target on $peer?';
  }

  @override
  String ng_h1xm_dm_settled(String target, String reply) {
    return 'Delivered to @$target: $reply';
  }

  @override
  String ng_h1xm_dm_in_progress(String target, String status) {
    return 'Admitted on @$target ($status). Check its chat for the reply.';
  }

  @override
  String ng_h1xm_dm_failed(String target, String reason) {
    return 'Delivery to @$target failed: $reason';
  }

  @override
  String ng_h1xm_dm_unknown(String target) {
    return 'Delivery outcome to @$target is unknown. Do not resend automatically — check the target bot’s chat first.';
  }

  @override
  String get ng_h1xm_relay_ops_section => 'Peer roster & outbox relay';

  @override
  String get ng_h1xm_relay_sync_action => 'Sync peer rosters';

  @override
  String get ng_h1xm_relay_sync_confirm_title =>
      'Sync agent rosters across gateways?';

  @override
  String ng_h1xm_relay_sync_confirm_body(String home, String peer) {
    return 'Share agent handles and titles between $home and $peer so bots can address each other across gateways?';
  }

  @override
  String ng_h1xm_relay_sync_done(String homeCount, String peerCount) {
    return 'Synced $homeCount local and $peerCount peer agents.';
  }

  @override
  String get ng_h1xm_relay_drain_action => 'Relay pending outbox';

  @override
  String get ng_h1xm_relay_outbox_pending_badge => 'Outbox mail pending';

  @override
  String get ng_h1xm_relay_drain_empty =>
      'No pending cross-gateway envelopes in outbox.';

  @override
  String ng_h1xm_relay_drain_summary(String count) {
    return 'Processed $count outbox envelopes.';
  }

  @override
  String get ng_h1xm_relay_no_peers =>
      'Add another signed-in gateway connection to use cross-gateway rooms and bot relay.';

  @override
  String get ng_h1xm_peer_changed_refresh =>
      'Saved peer connections changed. Select and confirm the refreshed peer again.';

  @override
  String get ng_h1xm_relay_sync_unavailable =>
      'Pairwise roster sync is disabled because gateways replace the entire remote roster on sync, which would drop other peers.';

  @override
  String get ng_h1mg_room_migration_title_pending => 'Migration in progress';

  @override
  String get ng_h1mg_room_migration_title_ready => 'Ready to finish migration';

  @override
  String get ng_h1mg_room_migration_title_uncertain =>
      'Confirming migration completion';

  @override
  String get ng_h1mg_room_migration_title_blocked =>
      'Migration needs attention';

  @override
  String ng_h1mg_room_migration_original_line(String room, String status) {
    return 'Original room: $room ($status)';
  }

  @override
  String ng_h1mg_room_migration_status_active(String revision) {
    return 'active · rev $revision';
  }

  @override
  String get ng_h1mg_room_migration_status_disbanded => 'disbanded';

  @override
  String get ng_h1mg_room_migration_status_drifted => 'changed on server';

  @override
  String get ng_h1mg_room_migration_status_unknown => 'status unverified';

  @override
  String ng_h1mg_room_migration_waiting_peers(String peers) {
    return 'Rejoin all retained peer bots ($peers) before finishing migration. Rejoining alone does not end the original room.';
  }

  @override
  String ng_h1mg_room_migration_missing_members(String peers) {
    return 'This replacement room no longer includes all retained peer bots ($peers). The original room was kept.';
  }

  @override
  String get ng_h1mg_room_migration_ready_hint =>
      'All retained peer bots are connected. Review and finish migration when you are ready to end the original room.';

  @override
  String get ng_h1mg_room_migration_finish_action => 'Finish migration';

  @override
  String get ng_h1mg_room_migration_retry_finish_action =>
      'Retry finish migration';

  @override
  String get ng_h1mg_room_migration_recheck_action => 'Check original room';

  @override
  String get ng_h1mg_room_migration_open_original_action =>
      'Open original room';

  @override
  String get ng_h1mg_room_migration_abandon_action => 'Dismiss migration';

  @override
  String get ng_h1mg_room_migration_finish_confirm_title =>
      'Finish migration and end original room?';

  @override
  String ng_h1mg_room_migration_finish_confirm_body(
    String replacement,
    String original,
  ) {
    return 'Replacement room $replacement has all retained peers connected. Ending original room $original will stop its work, revoke peer access, and permanently disband it.';
  }

  @override
  String get ng_h1mg_room_migration_finish_confirm_button =>
      'End original room';

  @override
  String get ng_h1mg_room_migration_abandon_confirm_title =>
      'Dismiss migration tracking?';

  @override
  String ng_h1mg_room_migration_abandon_confirm_body(String original) {
    return 'Original room $original will not be ended and remains untouched on the server. Clear this migration prompt from this device?';
  }

  @override
  String get ng_h1mg_room_migration_abandon_confirm_button => 'Dismiss';

  @override
  String ng_h1mg_room_migration_completed_banner(String original) {
    return 'Migration finished — original room $original was ended.';
  }

  @override
  String ng_h1mg_room_migration_source_drifted(String original, String detail) {
    return 'Original room $original changed since migration started ($detail). Migration was aborted safely so the changed room is not ended. Open the original room to review it or dismiss this notice.';
  }

  @override
  String ng_h1mg_room_migration_source_already_disbanded(String original) {
    return 'Original room $original is already disbanded. No further action is needed on it.';
  }

  @override
  String ng_h1mg_room_migration_uncertain_disband(String original) {
    return 'Could not confirm whether $original finished ending. Retry to check the original room status safely before acting again.';
  }

  @override
  String get ng_h1mg_room_migration_drift_authority =>
      'authority gateway changed';

  @override
  String get ng_h1mg_room_migration_drift_epoch => 'authority epoch changed';

  @override
  String get ng_h1mg_room_migration_drift_revision => 'revision changed';

  @override
  String get ng_h1mg_room_migration_drift_members => 'membership changed';

  @override
  String ng_h1mg_room_migration_disband_refused(
    String original,
    String reason,
  ) {
    return 'Could not end original room $original: $reason. The original room is still kept; retry when ready.';
  }

  @override
  String get ng_h1mg_room_migration_owner_switched =>
      'Connection or account changed. Reopen the room under the owning account to manage migration.';

  @override
  String get ng_h1mg_room_migration_replacement_disbanded =>
      'This replacement room was disbanded, so the migration cannot be finished from here.';

  @override
  String ng_h1mg_room_migration_original_probe_failed(
    String original,
    String reason,
  ) {
    return 'Could not verify original room $original: $reason. Retry to check status.';
  }

  @override
  String ng_h1mg_room_migration_outgoing_banner(
    String replacement,
    String removed,
  ) {
    return 'A replacement room ($replacement) was started for this room (removing $removed).';
  }

  @override
  String get ng_h1mg_room_migration_open_replacement_action =>
      'Open replacement';

  @override
  String get ng_h1mg_room_migration_storage_failed =>
      'Could not save room migration state on this device. Retry when device storage is available.';

  @override
  String get ng_h1mg_room_migration_identity_unavailable =>
      'Could not verify this connection\'s client certificate or credential identity for room migration.';

  @override
  String ng_cacheui_warm(String time) {
    return 'Cache warm · $time';
  }

  @override
  String get ng_cacheui_cold => 'Cache cold';

  @override
  String ng_cacheui_warm_semantics(String time) {
    return 'Prompt cache warm, $time remaining';
  }

  @override
  String get ng_cacheui_cold_semantics => 'Prompt cache cold';

  @override
  String get ng_cacheui_setting_status_title => 'Prompt cache status';

  @override
  String get ng_cacheui_setting_status_subtitle =>
      'Show whether the prompt cache is warm or cold above the context meter';

  @override
  String get ng_cacheui_setting_animate_title => 'Animate cache icon';

  @override
  String get ng_cacheui_setting_animate_subtitle =>
      'Play subtle flame and snowflake motion on the cache icon';

  @override
  String get ng_cacheui_setting_animate_disabled_hint =>
      'Turn on Prompt cache status to animate the icon';

  @override
  String get ng_discover_title => 'Discover';

  @override
  String get ng_discover_more_subtitle =>
      'Browse and install plugins, tools and skills';

  @override
  String get ng_discover_skills_tab => 'Skills';

  @override
  String get ng_discover_plugins_tab => 'Plugins';

  @override
  String get ng_discover_filter_all => 'All';

  @override
  String get ng_discover_filter_available => 'Available';

  @override
  String get ng_discover_filter_installed => 'Installed';

  @override
  String get ng_discover_search_skills_hint => 'Search skills';

  @override
  String get ng_discover_search_plugins_hint => 'Search plugins';

  @override
  String get ng_discover_source_filter_label => 'Source';

  @override
  String get ng_discover_source_all => 'All sources';

  @override
  String get ng_discover_tier_filter_label => 'Tier';

  @override
  String get ng_discover_tier_all => 'All tiers';

  @override
  String get ng_discover_category_filter_label => 'Category';

  @override
  String get ng_discover_category_all => 'All categories';

  @override
  String get ng_discover_status_installed => 'Installed';

  @override
  String get ng_discover_status_enabled => 'Enabled';

  @override
  String get ng_discover_status_disabled => 'Disabled';

  @override
  String get ng_discover_status_needs_setup => 'Needs setup';

  @override
  String get ng_discover_status_restart_required => 'Restart required';

  @override
  String get ng_discover_status_update_available => 'Update available';

  @override
  String get ng_discover_badge_featured => 'Featured';

  @override
  String get ng_discover_source_gateway => 'Gateway catalog';

  @override
  String get ng_discover_source_public_feed => 'Official Hermes catalog';

  @override
  String get ng_discover_check_updates => 'Check updates';

  @override
  String get ng_discover_checking_updates => 'Checking updates…';

  @override
  String get ng_discover_no_updates => 'Everything is up to date.';

  @override
  String ng_discover_updates_found(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count updates available',
      one: '1 update available',
    );
    return '$_temp0';
  }

  @override
  String ng_discover_update_check_failed(String error) {
    return 'Update check failed: $error';
  }

  @override
  String get ng_discover_update_check_unavailable =>
      'The check could not finish. Check the connection and try again.';

  @override
  String get ng_discover_update_check_partial =>
      'Some installed plugins could not be checked. Try again later.';

  @override
  String get ng_discover_empty_title => 'Nothing here yet';

  @override
  String get ng_discover_empty_filtered =>
      'No items match your current search or filters.';

  @override
  String get ng_discover_clear_filters => 'Clear filters';

  @override
  String get ng_discover_error_title => 'Could not load catalog';

  @override
  String get ng_discover_permission_denied_title => 'Permission denied';

  @override
  String get ng_discover_permission_denied_body =>
      'This gateway denied access to the catalog. Check your account permissions and retry.';

  @override
  String get ng_discover_unsupported_skills =>
      'This gateway does not support the skills discovery hub. Installed skills remain available.';

  @override
  String ng_discover_unsupported_plugins(String detail) {
    return 'Neither this gateway nor the official plugin feed could be loaded ($detail). You can still install from a verified Git repository or manage installed plugins below.';
  }

  @override
  String get ng_discover_retry => 'Retry';

  @override
  String get ng_discover_refresh => 'Refresh';

  @override
  String get ng_discover_details => 'Details';

  @override
  String get ng_discover_install => 'Install';

  @override
  String get ng_discover_installing => 'Installing…';

  @override
  String get ng_discover_enable => 'Enable';

  @override
  String get ng_discover_disable => 'Disable';

  @override
  String get ng_discover_update => 'Update';

  @override
  String get ng_discover_remove => 'Remove';

  @override
  String get ng_discover_install_from_git => 'Install from Git';

  @override
  String get ng_discover_git_source_label => 'Repository or owner/repo';

  @override
  String get ng_discover_git_source_hint =>
      'https://github.com/owner/repo or owner/repo#subdir';

  @override
  String get ng_discover_git_ref_label =>
      'Pinned commit SHA (optional 40-char hex)';

  @override
  String get ng_discover_git_ref_hint =>
      'Leave empty to resolve the exact commit first. Branch names are not allowed.';

  @override
  String get ng_discover_git_ref_invalid =>
      'Commit ref must be a full 40-character hex SHA. Branch names are not allowed.';

  @override
  String get ng_discover_inspect_action => 'Inspect source';

  @override
  String get ng_discover_inspecting => 'Inspecting source…';

  @override
  String get ng_discover_insecure_scheme_warning =>
      'This URL uses an unencrypted or local scheme. Prefer https:// or git@.';

  @override
  String get ng_discover_detail_origin => 'Source origin';

  @override
  String get ng_discover_detail_version => 'Version';

  @override
  String get ng_discover_detail_commit_ref => 'Pinned commit';

  @override
  String get ng_discover_detail_installed_ref => 'Installed commit';

  @override
  String get ng_discover_detail_platforms => 'Platforms';

  @override
  String get ng_discover_detail_requires_hermes => 'Requires Hermes';

  @override
  String get ng_discover_detail_permissions => 'Capabilities & permissions';

  @override
  String get ng_discover_detail_setup_env =>
      'Setup required (environment variables)';

  @override
  String get ng_discover_detail_known_issues => 'Setup & known caveats';

  @override
  String get ng_discover_detail_instructions =>
      'Skill instructions (read-only preview)';

  @override
  String ng_discover_detail_files(int count) {
    return 'Files ($count)';
  }

  @override
  String get ng_discover_detail_docs => 'Open documentation';

  @override
  String get ng_discover_detail_components => 'Detected components';

  @override
  String get ng_discover_detail_component_agent => 'Agent plugin';

  @override
  String get ng_discover_detail_component_desktop =>
      'Desktop UI half (not run on mobile)';

  @override
  String get ng_discover_plugin_code_warning =>
      'Plugins run code on the gateway host and may require a manual gateway restart to activate.';

  @override
  String get ng_discover_not_running_note =>
      'Installed does not mean active until enabled and any required gateway restart completes.';

  @override
  String ng_discover_confirm_install_title(String name) {
    return 'Install $name?';
  }

  @override
  String ng_discover_confirm_install_body(String target, String source) {
    return 'Target gateway: $target\nSource: $source';
  }

  @override
  String ng_discover_confirm_install_commit(String sha) {
    return 'Pinned commit: $sha';
  }

  @override
  String ng_discover_confirm_remove_title(String name) {
    return 'Remove $name?';
  }

  @override
  String ng_discover_confirm_remove_body(String name, String target) {
    return 'This will remove $name from $target. Installed files and configuration for this item on the gateway may be deleted or disabled.';
  }

  @override
  String get ng_discover_install_outcome_unknown =>
      'Install outcome unknown (connection lost or timed out). Refresh inventory first before trying again.';

  @override
  String ng_discover_install_spawned(String target) {
    return 'Install started on $target. Refresh to confirm completion.';
  }

  @override
  String ng_discover_install_success(String name, String target) {
    return '$name installed on $target.';
  }

  @override
  String get ng_discover_restart_banner =>
      'Gateway restart required to activate changes. Restart the gateway manually from Host operations when ready.';

  @override
  String ng_discover_setup_banner(String name, String items) {
    return 'Setup needed for $name: configure $items.';
  }

  @override
  String ng_discover_removed_blocked(String reason) {
    return 'Blocked from catalog: $reason';
  }

  @override
  String get ng_discover_owner_changed =>
      'Selected gateway or account changed. Pending details were closed.';

  @override
  String ng_discover_skill_scan_caution_title(String name) {
    return 'Security caution for $name';
  }

  @override
  String ng_discover_skill_scan_caution_body(String target, String findings) {
    return 'Target gateway: $target\nFindings: $findings\n\nInstall anyway?';
  }

  @override
  String get ng_discover_pending_install => 'Pending…';

  @override
  String get ng_discover_outcome_unknown_button => 'Outcome unknown';

  @override
  String ng_discover_install_spawned_pending(String target) {
    return 'Install running on $target. Refresh to check completion.';
  }

  @override
  String ng_discover_install_failed(String detail) {
    return 'Install failed: $detail';
  }

  @override
  String ng_discover_skill_caution_unavailable(String command) {
    return 'Caution install is unavailable via this gateway (remote install passes --yes without --force).\n\nReview findings and run manually on the gateway host if trusted:\n$command';
  }

  @override
  String ng_discover_disable_still_running(String name) {
    return '$name disabled in config; active handlers keep running until you manually restart the gateway.';
  }

  @override
  String get ng_discover_disabled_still_running_note =>
      'Disabled in config; active handlers remain running until manual gateway restart.';

  @override
  String ng_discover_missing_deps_banner(String name, String deps) {
    return '$name is on disk, but missing dependencies require a manual gateway restart: $deps';
  }

  @override
  String ng_discover_update_restart_banner(String name) {
    return '$name updated on disk. Manually restart the gateway when ready to activate it.';
  }

  @override
  String ng_discover_source_drifted(String name) {
    return 'Catalog source for $name changed before dispatch. Refresh and confirm the updated source.';
  }

  @override
  String get ng_discover_notice_title => 'Browse public directories?';

  @override
  String get ng_discover_notice_body =>
      'Discover contacts hermes-agent.nousresearch.com, nousresearch.github.io, clawhub.ai, browse.sh, and GitHub or listed HTTPS media hosts for artwork and demo videos. Only your search query is sent — never your credentials, cookies, chats or device ID.';

  @override
  String get ng_discover_notice_continue => 'Continue';

  @override
  String get ng_discover_notice_not_now => 'Not now';

  @override
  String ng_discover_installs_go_to(String target) {
    return 'Installs go to $target';
  }

  @override
  String get ng_discover_switch_target => 'Switch';

  @override
  String get ng_discover_disconnected_banner =>
      'Not connected to Hermes. You can browse, but installing is unavailable.';

  @override
  String get ng_discover_disconnected_reason => 'Connect to Hermes to install';

  @override
  String get ng_discover_search_hint => 'Search plugins, tools and skills';

  @override
  String get ng_discover_kind_all => 'All';

  @override
  String get ng_discover_kind_plugins => 'Plugins';

  @override
  String get ng_discover_kind_tools => 'Tools';

  @override
  String get ng_discover_kind_skills => 'Skills';

  @override
  String get ng_discover_kind_plugin_singular => 'Plugin';

  @override
  String get ng_discover_kind_tool_singular => 'Tool';

  @override
  String get ng_discover_kind_skill_singular => 'Skill';

  @override
  String get ng_discover_cat_browser => 'Browser';

  @override
  String get ng_discover_cat_writing => 'Writing';

  @override
  String get ng_discover_cat_design => 'Design';

  @override
  String get ng_discover_cat_coding => 'Coding';

  @override
  String get ng_discover_cat_research => 'Research';

  @override
  String get ng_discover_cat_data => 'Data';

  @override
  String get ng_discover_cat_productivity => 'Productivity';

  @override
  String get ng_discover_cat_media => 'Media';

  @override
  String get ng_discover_cat_voice => 'Voice';

  @override
  String get ng_discover_cat_memory => 'Memory';

  @override
  String get ng_discover_cat_automation => 'Automation';

  @override
  String get ng_discover_cat_models => 'Models';

  @override
  String get ng_discover_cat_messaging => 'Messaging';

  @override
  String get ng_discover_cat_desktop => 'Desktop';

  @override
  String get ng_discover_section_for_you => 'For you';

  @override
  String get ng_discover_section_popular => 'Popular';

  @override
  String get ng_discover_section_official_verified => 'Official and verified';

  @override
  String get ng_discover_section_new => 'New';

  @override
  String get ng_discover_section_new_catalogue => 'New since your last visit';

  @override
  String get ng_discover_section_browse_sh => 'Site skills (browse.sh)';

  @override
  String get ng_discover_section_hub => 'Hermes Skills Hub';

  @override
  String get ng_discover_section_search_results => 'Search results';

  @override
  String get ng_discover_tier_official => 'Official';

  @override
  String get ng_discover_tier_verified => 'Verified';

  @override
  String get ng_discover_tier_community => 'Community';

  @override
  String get ng_discover_tier_unknown => 'Unverified';

  @override
  String get ng_discover_tier_official_desc =>
      'Maintained by Nous Research and pinned to a reviewed commit.';

  @override
  String get ng_discover_tier_verified_desc =>
      'Reviewed by Nous Research or verified by its directory.';

  @override
  String get ng_discover_tier_community_desc =>
      'Published by the community. Hermes scans it before installing.';

  @override
  String get ng_discover_tier_unknown_desc =>
      'Trust level was not reported by the directory. Hermes scans it before installing.';

  @override
  String get ng_discover_dir_hermes_catalogue => 'Hermes Catalogue';

  @override
  String get ng_discover_dir_clawhub => 'ClawHub';

  @override
  String get ng_discover_dir_browse_sh => 'browse.sh';

  @override
  String get ng_discover_dir_hermes_hub => 'Hermes Hub';

  @override
  String ng_discover_stat_downloads(String count) {
    return '$count downloads';
  }

  @override
  String ng_discover_stat_installs(String count) {
    return '$count installs';
  }

  @override
  String ng_discover_stat_stars(String count) {
    return '$count stars';
  }

  @override
  String get ng_discover_stale_cache => 'Offline copy';

  @override
  String get ng_discover_section_error => 'Could not load this directory.';

  @override
  String get ng_discover_no_results => 'No matching plugins, tools or skills.';

  @override
  String ng_discover_by_maintainer(String maintainer) {
    return 'By $maintainer';
  }

  @override
  String ng_discover_version(String version) {
    return 'Version $version';
  }

  @override
  String get ng_discover_what_it_adds => 'What it adds';

  @override
  String get ng_discover_adds_tools => 'Tools';

  @override
  String get ng_discover_adds_hooks => 'Hooks';

  @override
  String get ng_discover_adds_middleware => 'Middleware';

  @override
  String get ng_discover_requires_env => 'Required environment variables';

  @override
  String get ng_discover_known_issues => 'Known issues';

  @override
  String get ng_discover_screenshots => 'Screenshots';

  @override
  String get ng_discover_demo => 'Demo';

  @override
  String get ng_discover_play_demo => 'Play demo';

  @override
  String get ng_discover_open_external_video => 'Open video externally';

  @override
  String get ng_discover_open_docs => 'Open documentation';

  @override
  String get ng_discover_skill_preview => 'SKILL.md preview';

  @override
  String get ng_discover_installed => 'Installed';

  @override
  String ng_discover_confirm_title(String name) {
    return 'Install $name?';
  }

  @override
  String ng_discover_confirm_body(
    String name,
    String directory,
    String tier,
    String target,
  ) {
    return 'Install $name from $directory ($tier) onto $target.';
  }

  @override
  String get ng_discover_community_warning =>
      'Not reviewed by Nous; Hermes scans it before installing.';

  @override
  String get ng_discover_install_refused => 'Installation refused';

  @override
  String get ng_discover_scan_blocked => 'Blocked by security scan';

  @override
  String get ng_discover_consent_title => 'Additional capabilities required';

  @override
  String get ng_discover_consent_accept => 'Accept and install';

  @override
  String get ng_discover_close => 'Close';

  @override
  String get ng_discover_setting_title => 'Discover public directories';

  @override
  String get ng_discover_setting_subtitle =>
      'Allow Discover to contact hermes-agent.nousresearch.com, nousresearch.github.io, clawhub.ai, browse.sh, and GitHub/media hosts. Turning this off immediately halts external directory requests.';

  @override
  String ng_gap_verbose_in_tokens(String count) {
    return 'in $count';
  }

  @override
  String ng_gap_verbose_out_tokens(String count) {
    return 'out $count';
  }

  @override
  String ng_gap_verbose_tools_count(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tools',
      one: '1 tool',
    );
    return '$_temp0';
  }

  @override
  String get ng_gap_clarify_images_unsupported =>
      'Image attachments require an active gateway session.';

  @override
  String get ng_gap_clarify_image_upload_failed =>
      'Could not upload image. Remove it or try again.';

  @override
  String get ng_gap_clarify_request_expired =>
      'This question is no longer active.';

  @override
  String get ng_gap_clarify_picker_busy =>
      'Finish the active image selection before opening another.';

  @override
  String get ng_free_models_title => 'Free models';

  @override
  String get ng_free_models_subtitle =>
      'Monitor free models on your providers and allocations';

  @override
  String get ng_free_models_notify_new_title => 'New free models';

  @override
  String get ng_free_models_notify_new_hint =>
      'Alert when a new free model appears on your configured providers';

  @override
  String get ng_free_models_notify_unavailable_title =>
      'Assigned free model unavailable';

  @override
  String get ng_free_models_notify_unavailable_hint =>
      'Alert when an allocated free model is removed or becomes paid';

  @override
  String get ng_free_models_consent_title => 'Direct provider catalog checks';

  @override
  String get ng_free_models_consent_body =>
      'Ares sends unauthenticated GET requests only to public provider model catalogs. No chat messages, queries, API keys, gateway tokens, or cookies are sent.';

  @override
  String get ng_free_models_consent_accept => 'Continue & load catalogs';

  @override
  String get ng_free_models_consent_enable => 'Allow & enable';

  @override
  String get ng_free_models_automotive_blocked =>
      'Free model catalog browsing and background polling are unavailable in Parked Automotive mode.';

  @override
  String get ng_free_models_refresh => 'Refresh catalogs';

  @override
  String ng_free_models_last_checked(String time) {
    return 'Last check: $time';
  }

  @override
  String get ng_free_models_never_checked => 'Not checked yet';

  @override
  String get ng_free_models_checking => 'Checking catalogs…';

  @override
  String get ng_free_models_stale => 'Stale';

  @override
  String get ng_free_models_search_hint => 'Search models, IDs, or providers';

  @override
  String get ng_free_models_filter_all_providers => 'All providers';

  @override
  String get ng_free_models_filter_all => 'All available';

  @override
  String get ng_free_models_filter_new => 'New';

  @override
  String get ng_free_models_filter_assigned => 'Assigned';

  @override
  String get ng_free_models_filter_removed => 'Removed';

  @override
  String get ng_free_models_filter_paid => 'No longer free';

  @override
  String get ng_free_models_providers_heading => 'Configured providers';

  @override
  String get ng_free_models_no_providers =>
      'No configured providers found on this gateway profile.';

  @override
  String get ng_free_models_unsupported_pricing =>
      'Unsupported pricing catalog';

  @override
  String get ng_free_models_provider_error =>
      'Check failed — showing last valid snapshot';

  @override
  String get ng_free_models_assigned_heading => 'Allocated free models';

  @override
  String get ng_free_models_available_heading => 'Available free models';

  @override
  String get ng_free_models_empty_models => 'No matching free models found.';

  @override
  String get ng_free_models_status_free => 'Free';

  @override
  String get ng_free_models_status_new => 'New free';

  @override
  String get ng_free_models_status_removed => 'Removed';

  @override
  String get ng_free_models_status_paid => 'No longer free';

  @override
  String get ng_free_models_status_rate_limited => 'Rate-limited';

  @override
  String get ng_free_models_status_unknown => 'Unknown price';

  @override
  String ng_free_models_context_tokens(String count) {
    return '$count context';
  }

  @override
  String get ng_free_models_tools => 'Tools';

  @override
  String get ng_free_models_reasoning => 'Reasoning';

  @override
  String get ng_free_models_allocations_heading => 'Ares allocations';

  @override
  String ng_free_models_coverage_partial(String reasons) {
    return 'Partial inventory: $reasons';
  }

  @override
  String get ng_free_models_open_pricing => 'Open provider pricing';

  @override
  String get ng_free_models_open_models => 'Open Model Management';

  @override
  String get ng_free_models_open_agents => 'Open Agents';

  @override
  String get ng_free_models_open_providers => 'Open Providers';

  @override
  String get ng_free_models_master_off_hint =>
      'Device notifications are turned off in Settings → Notifications.';

  @override
  String get ng_free_models_open_settings => 'Notification settings';

  @override
  String get ng_free_models_permission_denied_hint =>
      'Notification permission is denied by the OS.';

  @override
  String get ng_free_models_grant_permission => 'Allow notifications';

  @override
  String get ng_free_models_schedule_note =>
      'Checks run about every 60 minutes (OS best-effort; paused by force-stop or system battery limits) and on app resume if stale. Public catalog limits do not guarantee account quota.';

  @override
  String ng_free_models_batch_new_title(String count, String provider) {
    return '$count new free models on $provider';
  }

  @override
  String ng_free_models_single_new_title(String provider) {
    return 'New free model on $provider';
  }

  @override
  String get ng_free_models_removed_alert_title =>
      'Assigned free model removed';

  @override
  String get ng_free_models_paid_alert_title =>
      'Assigned free model is now paid';

  @override
  String ng_free_models_alert_affected(
    String model,
    String provider,
    String targets,
  ) {
    return '$model ($provider) — used by: $targets';
  }

  @override
  String get ng_free_models_tap_wrong_account =>
      'Switch back to that gateway and profile to view this alert.';

  @override
  String ng_free_models_alias_mapping(String alias, String canonical) {
    return 'Alias $alias → $canonical';
  }

  @override
  String get ng_free_models_open_monitor => 'Browse free models';

  @override
  String get ng_group_workspace_no_rooms =>
      'No matching group chats. Use + to create or join.';

  @override
  String get ng_group_workspace_rooms_unsupported =>
      'This gateway does not support group chats.';

  @override
  String get ng_group_workspace_expand => 'Show working agents';

  @override
  String get ng_group_workspace_collapse => 'Hide working agents';

  @override
  String get ng_group_workspace_no_active => 'No agents working';

  @override
  String get ng_group_workspace_chat_unavailable => 'Current chat unavailable';

  @override
  String get ng_group_workspace_kanban_unavailable =>
      'Room task links are unavailable on this gateway.';

  @override
  String ng_group_workspace_active(int count) {
    return '$count active agents';
  }

  @override
  String get ng_group_workspace_expand_groups => 'Expand group chats';

  @override
  String get ng_group_workspace_collapse_groups => 'Collapse group chats';

  @override
  String get ng_group_feedback_checking => 'Checking execution state';

  @override
  String get ng_group_feedback_unavailable => 'Updates unavailable · retrying';

  @override
  String get ng_group_feedback_stopping => 'Stopping';

  @override
  String get ng_group_feedback_attention => 'Needs attention';

  @override
  String get ng_group_feedback_round_limit => 'Paused · round limit';

  @override
  String get ng_group_feedback_message_limit => 'Paused · message limit';

  @override
  String get ng_group_feedback_time_limit => 'Paused · time limit';

  @override
  String get ng_group_feedback_provider_limit => 'Paused · provider limit';

  @override
  String get ng_group_feedback_quiescent =>
      'No runnable turns · completion not confirmed';

  @override
  String ng_group_feedback_checked(String time) {
    return 'Checked $time';
  }

  @override
  String ng_group_feedback_last_activity(String activity) {
    return 'Last activity: $activity';
  }

  @override
  String get ng_group_feedback_quiet_short => 'No runnable turns';

  @override
  String get ng_room_tasks_empty => 'No confirmed room tasks';

  @override
  String get ng_room_tasks_failed =>
      'Room task links or details could not be read';

  @override
  String ng_room_tasks_blocked(int count) {
    return '$count blocked';
  }

  @override
  String get managed_server_title => 'Separate Ares-managed server';

  @override
  String get managed_server_existing_core =>
      'The existing host updater follows its installed origin. It cannot install the Ares shared-context core. You can opt in to a separate managed server instead; the original connection is kept.';

  @override
  String get managed_server_body =>
      'Opt-in installation over verified SSH, for non-root Linux/macOS accounts with Python 3.11+, git, bash and curl. This creates a separate private runtime and home. No provider credentials, history, profiles, services or existing Hermes installations are copied or changed. Configure providers separately. Android embedded runtimes, Docker/system installs and public listeners are not supported. Version 1 starts on loopback only; remote access requires a separately configured secure tunnel. No connection is added automatically. Existing managed versions and unknown/busy transactions are refused, not overwritten.';

  @override
  String get managed_server_install => 'Install separate server';

  @override
  String get managed_server_start => 'Start on loopback (separate consent)';

  @override
  String get managed_server_receipt => 'Read existing action receipt';

  @override
  String managed_server_consent(
    String identity,
    String fingerprint,
    String release,
  ) {
    return 'Confirm the SSH account $identity and independently verified host key:\n$fingerprint\n\nInstall $release only in ~/.local/share/ares-server. Downloads and dependency installation use the owned prefix. No root/sudo install or automatic migration. Closing this screen stops client admission but an already admitted remote step may finish; read its receipt instead of retrying. Installation does not activate the server.';
  }

  @override
  String get managed_server_start_consent =>
      'Start only the staged, verified Ares-managed server on authenticated loopback. This does not restart the original server, expose a public/LAN listener, configure a provider, enable sharing or add a connection. A new session is not the original chat. After a lost response, read the action receipt; do not start another copy.';

  @override
  String get managed_server_progress =>
      'Operation admitted. Waiting for the exact durable receipt and native readback…';

  @override
  String get managed_server_progress_short => 'Working…';

  @override
  String get managed_server_staged =>
      'Separate server staged. Authenticated runtime.describe and chat.bridge.describe passed in a disposable home. The managed instance is not started. Separate start consent is required.';

  @override
  String get managed_server_ready =>
      'Managed instance started on loopback. Authenticated native readbacks passed; sharing remains off. Provider setup and a secure tunnel are separate. The original connection has not changed.';

  @override
  String get managed_server_unknown =>
      'No verified result. The host, key, release download or receipt may be unavailable, or the owner changed. Do not retry the installation or start another copy. Read the existing action receipt on the same verified SSH account.';

  @override
  String managed_server_refused(String reason) {
    return 'Managed operation refused: $reason. No compatibility or connection is claimed.';
  }

  @override
  String get whats_new_531_managed_server =>
      'Optional separate Ares-managed shared-context server installation over verified SSH. Existing servers, providers and history stay untouched. Installation and loopback activation require separate consent; no automatic migration or public listener.';

  @override
  String get ng_host_browser_trackpad => 'Trackpad';

  @override
  String get ng_host_browser_trackpad_hint =>
      'Drag to move the cursor. Tap to click.';

  @override
  String get ng_host_browser_click => 'Click';

  @override
  String get whats_new_531_html_files =>
      'HTML files now open as rendered previews, with a Source toggle.';

  @override
  String get whats_new_531_group_completion =>
      'In lead-led groups, completed work returns to the lead automatically within room limits. Requires the updated server.';

  @override
  String get whats_new_531_browser_precision =>
      'Remote browser control now has a trackpad. The updated browser plugin preserves the point you tap.';

  @override
  String get group_hide_idle => 'Hide idle/pass entries';

  @override
  String get group_push_messages => 'Background group messages';

  @override
  String get group_push_idle => 'Notify about passes (all subscribed groups)';

  @override
  String get group_push_disclosure =>
      'First enable background notifications in Settings. Requires an updated server and an explicit operator grant for this room. Changing this selection renews encrypted consent; previous notifications are discarded.';

  @override
  String get group_task_actions => 'Tasks';

  @override
  String get group_task_create => 'Create task';

  @override
  String get group_task_assign => 'Assign / reassign task';

  @override
  String get group_task_board => 'Board';

  @override
  String get group_task_card => 'Task';

  @override
  String get group_task_title => 'Title';

  @override
  String get group_task_description => 'Description';

  @override
  String get group_task_agent => 'Agent';

  @override
  String get group_task_close => 'Close';

  @override
  String get group_task_scheduling =>
      'The server schedules assigned tasks. Reassignment may stop the current worker. Saving does not confirm that an agent has started.';

  @override
  String get group_task_board_only =>
      'Board task only: this server cannot attach a manually created task to this group. The saved board and task ID remain available here until you close this dialog.';

  @override
  String get group_task_peer =>
      'Peer agents cannot be assigned through this server’s local Kanban API.';

  @override
  String get group_task_saved => 'Saved and verified';

  @override
  String get group_task_failed =>
      'Unavailable or changed. Close and reopen to refresh permissions and targets.';

  @override
  String get group_task_unverified =>
      'Could not verify the write result. Check the board before creating another task.';

  @override
  String get group_task_open_board => 'Open board task';

  @override
  String get ng_wheel_list_view => 'List view';

  @override
  String get ng_wheel_picker_view => 'Wheel view';

  @override
  String get ng_wheel_previous => 'Previous';

  @override
  String get ng_wheel_next => 'Next';

  @override
  String get maintenance_title => 'Server maintenance over SSH';

  @override
  String get maintenance_body =>
      'Update this existing server, not a second server. The reviewed delta preserves unrelated provider changes and settings. Supported discovery covers the owned macOS launchd gateway and dashboard, normal Linux user-systemd services, and verified native manual gateways. Windows servers and unknown or busy consumers are refused. Only baseline 750c82d8 in ~/.hermes/hermes-agent is accepted. Use this connection\'s hostname. Staging does not change Core. Stop/apply and restart each require separate approval.';

  @override
  String get maintenance_stage => 'Stage verified delta';

  @override
  String get maintenance_stop_apply => 'Stop server and apply';

  @override
  String get maintenance_activate => 'Approve restart';

  @override
  String get maintenance_rollback =>
      'Roll back verified files; keep server stopped';

  @override
  String get maintenance_staged =>
      'Staged. Core is unchanged and the server has not been stopped.';

  @override
  String get maintenance_applied =>
      'Applied. The server is offline. Restart needs separate approval.';

  @override
  String get maintenance_activated =>
      'Started, but the authenticated running feature is not yet verified. Read the receipt; do not restart again.';

  @override
  String get maintenance_unknown =>
      'The result is uncertain. Read the saved receipt. Do not repeat a mutating operation. Partial changes remain stopped and need owner review.';

  @override
  String get maintenance_apply_consent =>
      'This takes the existing gateway, its owned dashboard and all served profiles offline. Use native stop without interrupt approval; leave the supervisor\'s shutdown policy unchanged. Apply only the reviewed delta after every known consumer is proven stopped. Busy, unknown or conflicting state is refused. No automatic restart. Approve stop and apply?';

  @override
  String get maintenance_activate_consent =>
      'Restart the same owned services with the verified files? Ares checks the actual running processes and authenticated Core feature. Model, providers, settings and rooms are unchanged.';

  @override
  String get maintenance_restart_old => 'Approve restart of restored Core';

  @override
  String get maintenance_restart_old_consent =>
      'Restart the same owned services with the exact restored old files? Ares verifies the old hashes and running process. This is a rollback, not confirmation that the new Core feature is ready.';

  @override
  String get maintenance_rolled_back_running =>
      'Restored Core is running and verified. It is not marked ready for the new feature.';

  @override
  String get maintenance_rolled_back_stopped =>
      'Old files restored and verified. The server remains offline; restarting old Core needs separate approval.';

  @override
  String get maintenance_new_action =>
      'Verify completed action and allow a new request';

  @override
  String get maintenance_new_action_consent =>
      'Recheck the terminal receipt, current file hashes and running server before retiring this completed action. This does not stop, apply or restart anything. Unknown or unfinished mutations remain fenced. A new request needs its own approval.';

  @override
  String get whats_new_532_kanban_bar =>
      'Group chats now show a persistent yellow active or red blocked Kanban bar that expands with tasks and agents, and opens verified worker chats when supported by a compatible gateway.';

  @override
  String get whats_new_532_group_activity =>
      'Group activity expansion now lists all working agents, with improved keyboard layout and safer navigation fencing.';

  @override
  String get maintenance_inspect => 'Check readiness';

  @override
  String get maintenance_inspect_consent =>
      'Run a read-only readiness check over SSH? No services are stopped and no files are changed.';

  @override
  String get maintenance_voice_not_needed =>
      'Readiness check passed. No standalone Voice service is running; use the standard update flow.';

  @override
  String get maintenance_voice_available =>
      'Readiness check passed. The known idle Voice service can be temporarily paused and restored after verified activation or rollback.';

  @override
  String get maintenance_voice_busy =>
      'Readiness check found active work on the server or Voice service. Wait until idle; no services were stopped.';

  @override
  String get maintenance_voice_unsupported =>
      'Readiness check blocked. Unknown, foreign, or unverified services or files cannot use Voice cooperation.';

  @override
  String get maintenance_voice_consent_checkbox =>
      'Temporarily pause the verified Voice service before staging and restore it after verified completion or cancel';

  @override
  String get maintenance_stage_voice => 'Pause Voice and stage verified delta';

  @override
  String get maintenance_stage_voice_consent =>
      'Recheck all baseline files, owner binding, and idle status, then stop only the verified standalone Voice service using the public CLI before staging backups. Core files are not changed at this step. Approve Voice pause and stage?';

  @override
  String get maintenance_voice_paused =>
      'Verified Voice service is paused for this maintenance action. Restore it after verified Core activation, rollback, or cancel.';

  @override
  String get maintenance_voice_restored =>
      'Verified Voice service has been restored and confirmed running.';

  @override
  String get maintenance_voice_stopped_staging =>
      'Voice was stopped, but staging was refused before any Core file changed. Core is unchanged; use Restore Voice to recover.';

  @override
  String get maintenance_restore_voice => 'Restore Voice service';

  @override
  String get maintenance_restore_voice_consent =>
      'Start only the verified standalone Voice service after confirming Core files and the running server? Ares verifies the new Voice process and freshness. No automatic retries.';

  @override
  String get maintenance_cancel_restore_voice =>
      'Cancel update and restore Voice';

  @override
  String get maintenance_cancel_restore_voice_consent =>
      'Cancel without changing Core and restore only the verified standalone Voice service? The saved maintenance receipt remains in the ledger for review.';

  @override
  String get maintenance_cancelled_voice_restored =>
      'Update cancelled before applying Core. Old Core and the verified Voice service are running.';

  @override
  String get maintenance_ux_title => 'Update your server';

  @override
  String get maintenance_ux_benefit =>
      'Updates the Hermes software on your server so group chats can hand tasks to agents and get a report back when each one is done, and so you can upload files up to 256 MiB (files over 25 MiB need this update).';

  @override
  String get maintenance_ux_target_label => 'Target server';

  @override
  String get maintenance_ux_not_checked => 'Not checked yet';

  @override
  String get maintenance_ux_not_checked_hint =>
      'Check your server to begin. Checking is read-only — nothing will be stopped or changed.';

  @override
  String maintenance_ux_last_checked(String time) {
    return 'Last observed at $time';
  }

  @override
  String get maintenance_ux_saved_record_banner =>
      'Saved from an earlier session — recheck needed for current server status.';

  @override
  String get maintenance_ux_badge_not_checked => 'Not checked yet';

  @override
  String get maintenance_ux_badge_checking => 'In progress';

  @override
  String get maintenance_ux_badge_ready_to_prepare => 'Ready to prepare';

  @override
  String get maintenance_ux_badge_busy => 'Server busy';

  @override
  String get maintenance_ux_badge_blocked => 'Not ready';

  @override
  String get maintenance_ux_badge_prepared => 'Files prepared';

  @override
  String get maintenance_ux_badge_restart_required => 'Restart required';

  @override
  String get maintenance_ux_badge_awaiting_verify => 'Awaiting verification';

  @override
  String get maintenance_ux_badge_voice_paused => 'Voice paused';

  @override
  String get maintenance_ux_badge_updated => 'Updated';

  @override
  String get maintenance_ux_badge_rolled_back => 'Previous version restored';

  @override
  String get maintenance_ux_badge_cancelled => 'Update cancelled';

  @override
  String get maintenance_ux_badge_uncertain => 'Status check needed';

  @override
  String get maintenance_ux_steps_heading => 'Update steps';

  @override
  String get maintenance_ux_step_check => 'Check';

  @override
  String get maintenance_ux_step_prepare => 'Prepare';

  @override
  String get maintenance_ux_step_install => 'Install';

  @override
  String get maintenance_ux_step_restart => 'Restart & verify';

  @override
  String get maintenance_ux_step_restore_voice => 'Restore Voice';

  @override
  String get maintenance_ux_how_it_works =>
      'How it works: Ares signs in to your server over SSH and runs each step only after you approve it. Checking changes nothing. Your settings, models, chats and rooms are kept, and you can restore the previous version if anything goes wrong.';

  @override
  String get maintenance_ux_step_check_desc =>
      'looks at your server without changing anything, and makes sure no chats or tasks are running.';

  @override
  String get maintenance_ux_step_prepare_desc =>
      'downloads the update and backs up your current files. Your server keeps running.';

  @override
  String get maintenance_ux_step_install_desc =>
      'stops your server for a moment and puts the new files in place.';

  @override
  String get maintenance_ux_step_restart_desc =>
      'starts your server again and checks that the update works.';

  @override
  String maintenance_ux_progress_step(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get maintenance_ux_trust_title => 'Trust this server?';

  @override
  String maintenance_ux_trust_body(String host) {
    return 'This is the first time Ares has connected to $host over SSH, and your gateway could not confirm which machine it is. This is the server\'s SSH key fingerprint:';
  }

  @override
  String get maintenance_ux_trust_note =>
      'To check it, run ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub on the server. Ares remembers your answer and stops if this server\'s key ever changes.';

  @override
  String get maintenance_ux_trust_accept => 'Trust and continue';

  @override
  String get maintenance_ux_err_host_key_gateway_body =>
      'The server at this address is not the machine your gateway runs on: its SSH key does not match the keys your gateway reports. Ares stopped before signing in. If you reach the server through another address or a container, enter its fingerprint in the SSH dialog.';

  @override
  String get maintenance_ux_err_host_key_changed_body =>
      'This server\'s SSH key is different from the one you approved before. That can happen after reinstalling the server, but it can also mean someone is intercepting the connection. Ares stopped before signing in. If you expected the change, enter the new fingerprint in the SSH dialog.';

  @override
  String get maintenance_ux_phase_preparing =>
      'Preparing verified update check...';

  @override
  String get maintenance_ux_phase_connecting => 'Connecting over SSH...';

  @override
  String get maintenance_ux_phase_sending => 'Sending request to server...';

  @override
  String get maintenance_ux_phase_waiting => 'Waiting for server result...';

  @override
  String get maintenance_ux_phase_verifying =>
      'Verifying authenticated server runtime...';

  @override
  String maintenance_ux_elapsed_seconds(int seconds) {
    return 'Elapsed: ${seconds}s';
  }

  @override
  String get maintenance_ux_cta_check => 'Check server';

  @override
  String get maintenance_ux_cta_check_again => 'Check server again';

  @override
  String get maintenance_ux_cta_prepare => 'Prepare update';

  @override
  String get maintenance_ux_cta_prepare_voice => 'Pause Voice & prepare';

  @override
  String get maintenance_ux_cta_install => 'Stop server & install';

  @override
  String get maintenance_ux_cta_restart => 'Restart & verify server';

  @override
  String get maintenance_ux_cta_restore_voice => 'Restore Voice service';

  @override
  String get maintenance_ux_cta_cancel_voice => 'Cancel update & restore Voice';

  @override
  String get maintenance_ux_cta_check_status => 'Check update status';

  @override
  String get maintenance_ux_cta_reconcile_voice => 'Check pending Voice status';

  @override
  String get maintenance_ux_cta_rollback => 'Roll back to previous files';

  @override
  String get maintenance_ux_cta_restart_old => 'Restart previous server';

  @override
  String get maintenance_ux_cta_finish => 'Verify & allow future updates';

  @override
  String get maintenance_ux_cta_recheck => 'Recheck server';

  @override
  String get maintenance_ux_state_ready_prepare_body =>
      'Server check passed. Your server is ready to prepare the update. Preparing downloads and verifies backups without stopping your server or changing Core files.';

  @override
  String get maintenance_ux_state_ready_prepare_voice_body =>
      'Server check passed. Your standalone Voice service is idle and can be paused safely while updating. Preparing does not change Core files.';

  @override
  String get maintenance_ux_state_busy_body =>
      'Hermes is busy: chats or tasks are running on your server, including chats open in this app. Wait until they finish, then check again. Nothing was stopped or changed.';

  @override
  String get maintenance_ux_state_unsupported_body =>
      'This server setup is not ready for an automatic update right now. No services were stopped and no files were changed.';

  @override
  String get maintenance_ux_state_staged_body =>
      'Update files are prepared. Your server is unchanged and still running the previous version. Installing will briefly stop your server and apply the new files; restarting requires a separate approval.';

  @override
  String get maintenance_ux_state_staged_voice_note =>
      'Voice service is paused for this update. You can install now, or cancel and restore Voice without changing Core.';

  @override
  String get maintenance_ux_state_voice_stopped_body =>
      'Voice was paused, but preparing the update was refused before any Core files changed. Core is unchanged — restore Voice now.';

  @override
  String get maintenance_ux_state_applied_body =>
      'Update files are installed and your server is currently offline. Approve restart to bring your server back online and verify group task completion.';

  @override
  String get maintenance_ux_state_activated_body =>
      'The server restarted, but the updated group task feature has not been confirmed yet. Check update status — do not restart again.';

  @override
  String get maintenance_ux_state_core_verified_voice_body =>
      'The server update is verified, but Voice is still paused. Restore Voice to finish the update.';

  @override
  String get maintenance_ux_state_ready_body =>
      'Your server is updated and verified. Group task links and completion are ready to use.';

  @override
  String get maintenance_ux_state_ready_voice_note =>
      'Your Voice service has also been restored and verified running.';

  @override
  String get maintenance_ux_state_rolled_back_stopped_body =>
      'The previous server files were restored and verified. Your server is currently offline and has not been updated. Restart the previous server when ready.';

  @override
  String get maintenance_ux_state_rolled_back_running_body =>
      'Your server is running the restored previous version. The new update is not installed.';

  @override
  String get maintenance_ux_state_cancelled_body =>
      'The update was cancelled before Core files changed. Your previous server and Voice service are running.';

  @override
  String get maintenance_ux_state_pending_local_body =>
      'An earlier update record was found on this device. This is a saved local record, not a live server check — recheck update status before taking another step.';

  @override
  String get maintenance_ux_state_unknown_body =>
      'The last update step could not be confirmed. Do not repeat it. Check the saved receipt on your server to see its actual state.';

  @override
  String get maintenance_ux_state_refused_body =>
      'The server refused this step to protect your installation. Check the reason below before continuing.';

  @override
  String maintenance_ux_ssh_body(String host) {
    return 'Sign in to $host with the username and password you use for SSH on that machine. Ares uses the password once and never saves it.';
  }

  @override
  String maintenance_ux_ssh_host_helper(String host) {
    return 'Must match this server host: $host';
  }

  @override
  String maintenance_ux_confirm_target(String target) {
    return 'Target: $target';
  }

  @override
  String get maintenance_ux_confirm_inspect =>
      'Run a read-only check on this server? Nothing will be stopped and no files will be changed.';

  @override
  String get maintenance_ux_confirm_stage =>
      'Prepare verified update backups on this server? Your server stays online and Core files will not change.';

  @override
  String get maintenance_ux_confirm_stage_voice =>
      'Pause the idle Voice service and prepare verified update backups? Core files will not change at this step.';

  @override
  String get maintenance_ux_confirm_apply =>
      'Temporarily stop your server and dashboard to install the verified update files? Settings, models, and rooms are preserved. Restart requires a separate confirmation.';

  @override
  String get maintenance_ux_confirm_activate =>
      'Restart your server with the updated files and verify group task completion? Settings, models, and rooms stay unchanged.';

  @override
  String get maintenance_ux_confirm_restore_voice =>
      'Start your standalone Voice service again and verify it is running?';

  @override
  String get maintenance_ux_confirm_cancel_voice =>
      'Cancel this update without changing Core files and restart your Voice service?';

  @override
  String get maintenance_ux_confirm_receipt =>
      'Read the server\'s saved update receipt? This is read-only and will not stop or change anything.';

  @override
  String get maintenance_ux_confirm_reconcile_voice =>
      'Check the pending Voice step without repeating it? Nothing will be stopped or started.';

  @override
  String get maintenance_ux_confirm_rollback =>
      'Restore the previous verified Core files and keep the server offline? Restarting requires a separate confirmation.';

  @override
  String get maintenance_ux_confirm_restart_old =>
      'Restart your server with the restored previous version? The new update will not be active.';

  @override
  String get maintenance_ux_confirm_renew =>
      'Verify the completed update on the server and clear this finished record? Nothing will be stopped or restarted.';

  @override
  String get maintenance_ux_err_wrong_host_title => 'Wrong server host entered';

  @override
  String maintenance_ux_err_wrong_host_body(String host) {
    return 'This connection requires the exact host $host. Enter $host in the SSH dialog. No changes were made to your server.';
  }

  @override
  String get maintenance_ux_err_invalid_ssh_title => 'Invalid SSH details';

  @override
  String get maintenance_ux_err_invalid_ssh_body =>
      'Check the host, port and username. A fingerprint is optional; if you enter one it must be SHA256: followed by 43 characters. No changes were made to your server.';

  @override
  String get maintenance_ux_err_missing_password_title =>
      'SSH password required';

  @override
  String get maintenance_ux_err_missing_password_body =>
      'Enter your SSH password to connect. Passwords are never saved. No changes were made to your server.';

  @override
  String get maintenance_ux_err_host_key_title =>
      'SSH host key fingerprint did not match';

  @override
  String get maintenance_ux_err_host_key_body =>
      'The server\'s SSH host key did not match the pinned fingerprint you entered. Verify the fingerprint before trying again. No changes were made to your server.';

  @override
  String get maintenance_ux_err_auth_title => 'SSH sign-in failed';

  @override
  String get maintenance_ux_err_auth_body =>
      'Check your SSH username and password and try again. No changes were made to your server.';

  @override
  String get maintenance_ux_err_connection_title => 'Could not reach server';

  @override
  String get maintenance_ux_err_connection_body_readonly =>
      'Check that your server is online and reachable on the network, then try again. No changes were made to your server.';

  @override
  String get maintenance_ux_err_connection_body_uncertain =>
      'The connection dropped after this update step was sent. Do not assume the server is unchanged — check update status first.';

  @override
  String get maintenance_ux_err_timeout_title =>
      'Server did not respond in time';

  @override
  String get maintenance_ux_err_timeout_body_readonly =>
      'The check timed out before finishing. Verify network connectivity and try again. No changes were made.';

  @override
  String get maintenance_ux_err_timeout_body_uncertain =>
      'The request timed out after being sent. Check update status before taking another action.';

  @override
  String get maintenance_ux_err_target_changed_title =>
      'SSH target or saved record changed';

  @override
  String get maintenance_ux_err_target_changed_body =>
      'Use the same SSH host, port, user, and fingerprint that started this update, or recheck first.';

  @override
  String get maintenance_ux_err_diff_release_title =>
      'Previous update from another version is pending';

  @override
  String get maintenance_ux_err_diff_release_body =>
      'Check update status first to finish or verify the earlier update record before starting a new one.';

  @override
  String get maintenance_ux_err_blocked_title =>
      'Action blocked to protect your server';

  @override
  String get maintenance_ux_err_blocked_body =>
      'An unfinished update is already recorded. Check update status instead of repeating a step.';

  @override
  String get maintenance_ux_err_voice_not_restored_title =>
      'Voice service must be restored first';

  @override
  String get maintenance_ux_err_voice_not_restored_body =>
      'Restore your paused Voice service before finishing this update record.';

  @override
  String get maintenance_ux_err_unverified_title =>
      'Could not verify running server';

  @override
  String get maintenance_ux_err_unverified_body =>
      'The server process could not be confirmed over the authenticated connection. Check update status after the server finishes starting.';

  @override
  String get maintenance_ux_err_malformed_title =>
      'Server response could not be verified';

  @override
  String get maintenance_ux_err_malformed_body_readonly =>
      'The server returned an unreadable or mismatched receipt. No changes were made to your server.';

  @override
  String get maintenance_ux_err_malformed_body_uncertain =>
      'The server returned an unreadable receipt after the step was sent. Check update status before continuing.';

  @override
  String get maintenance_ux_err_stale_title =>
      'Active server connection changed';

  @override
  String get maintenance_ux_err_stale_body =>
      'Return to Server plugins and reopen this screen for your current server.';

  @override
  String get maintenance_ux_err_unknown_title => 'Something went wrong';

  @override
  String get maintenance_ux_err_unknown_body_readonly =>
      'The check could not be completed. No changes were made to your server. You can copy a safe diagnostic report below.';

  @override
  String get maintenance_ux_err_unknown_body_uncertain =>
      'The step ended before confirmation was received. Check update status before continuing.';

  @override
  String get maintenance_ux_reason_busy =>
      'Chats or tasks are still running on your server or Voice service.';

  @override
  String get maintenance_ux_reason_restarting =>
      'Hermes is restarting on your server. The update waits until it is back and nothing is running.';

  @override
  String get maintenance_ux_reason_other_gateway =>
      'Another gateway process is running on this server.';

  @override
  String get maintenance_ux_reason_unsupported_env =>
      'This server\'s installation or service manager is not supported for automatic updates.';

  @override
  String get maintenance_ux_reason_baseline =>
      'The server\'s current files do not match the expected baseline version.';

  @override
  String get maintenance_ux_reason_lifecycle =>
      'The server did not confirm stopping or starting cleanly.';

  @override
  String get maintenance_ux_reason_voice_unavail =>
      'The standalone Voice service could not be controlled automatically.';

  @override
  String get maintenance_ux_reason_generic =>
      'The server refused this step to keep your setup safe.';

  @override
  String get maintenance_ux_details_title => 'Technical details & recovery';

  @override
  String get maintenance_ux_copy_diagnostic => 'Copy diagnostic report';

  @override
  String get maintenance_ux_diagnostic_copied =>
      'Diagnostic report copied (no passwords included).';

  @override
  String get maintenance_ux_details_version => 'Update version';

  @override
  String get maintenance_ux_details_action_id => 'Action ID';

  @override
  String get maintenance_ux_details_raw_state => 'Raw state';

  @override
  String get maintenance_ux_details_raw_code => 'Diagnostic code';

  @override
  String get maintenance_ux_details_recovery => 'Recovery actions';

  @override
  String get whats_new_533_guided_maintenance =>
      'Guided server maintenance over verified SSH now shows real step progress, clear error explanations and a safe next action, while keeping explicit approval for each step.';

  @override
  String get whats_new_533_group_labels_files =>
      'Group chats now display server-provided author labels accurately and show group files as cards with Save and Share actions.';

  @override
  String get ng_room_sender_automated => 'Automated update';

  @override
  String get ng_room_sender_unknown => 'Unknown sender';

  @override
  String get ng_room_media_unavailable => 'File unavailable';

  @override
  String get ng_room_media_unavailable_origin =>
      'File unavailable from this sender on this gateway.';

  @override
  String get attachment_unauthorized => 'Not authorized to download this file.';

  @override
  String get attachment_not_found => 'File not found on the gateway.';

  @override
  String get attachment_download_cancelled => 'Download cancelled.';

  @override
  String get attachment_cancel_download => 'Cancel download';

  @override
  String get attachment_save_file => 'Save file';

  @override
  String attachment_kanban_label(String id) {
    return 'Kanban attachment #$id';
  }

  @override
  String ng_board_upload_too_large(int limitMb) {
    return 'File exceeds the $limitMb MB upload limit.';
  }

  @override
  String ng_board_upload_memory_limit(int limitMb) {
    return 'This browser can only upload files up to $limitMb MB in memory.';
  }

  @override
  String get whats_new_534_free_models_deadline =>
      'Free-model background checks now stop cleanly when their time budget expires without issuing extra bot requests.';

  @override
  String get whats_new_534_video_cleanup =>
      'Video previews clean up their temporary files safely.';

  @override
  String get whats_new_535_gateway_html_preview =>
      'HTML files your agent creates on your Hermes server now open in Ares\'s sandboxed preview, instead of showing an error.';

  @override
  String get whats_new_535_status_bar_collapse =>
      'Turning off context usage in the status bar settings now hides the meter and its breakdown. With every status item turned off, the status bar takes no space.';

  @override
  String get whats_new_535_custom_headers_auth =>
      'Custom request headers you add for your gateway are now also sent when refreshing your sign-in token, on the fallback health check and on password sign-in.';

  @override
  String get whats_new_536_context_meter_default =>
      'The context meter shows again by default. You can still hide it from Status in the + menu, and Ares remembers your choice.';

  @override
  String get whats_new_536_status_chips_keyboard =>
      'Status chips above the message box are no longer cut off when the keyboard is open. If there isn\'t room, a row hides until the keyboard closes.';

  @override
  String get whats_new_536_server_update_ssh =>
      'Updating your server no longer needs an SSH fingerprint: Ares confirms the server with your gateway, or asks you once. Each step now says what it does, and progress uses the same bar as the context meter.';

  @override
  String get whats_new_537_enter_sends =>
      'Enter now sends your message every time, including in group chats, and Shift+Enter adds a new line. To have Enter add a new line instead, turn it on under Keyboard shortcuts in Settings.';

  @override
  String get whats_new_537_send_button_spacing =>
      'The send button no longer touches the edge of the message box.';

  @override
  String get ng_booster_title => 'Quota booster';

  @override
  String ng_booster_intro(int hours) {
    return 'When a subscription allowance resets within $hours h and still has quota left, the gateway makes that model the default at high effort, then switches back when the allowance runs out or resets.';
  }

  @override
  String get ng_booster_state_boosting => 'Boosting';

  @override
  String get ng_booster_state_watching => 'Watching';

  @override
  String get ng_booster_state_observe => 'Observe only';

  @override
  String get ng_booster_state_paused => 'Paused';

  @override
  String get ng_booster_pause => 'Pause';

  @override
  String get ng_booster_resume => 'Resume';

  @override
  String get ng_booster_paused_toast => 'Booster paused.';

  @override
  String get ng_booster_resumed_toast => 'Booster resumed.';

  @override
  String get ng_booster_action_failed =>
      'Couldn\'t change the booster. Try again.';

  @override
  String get ng_booster_unavailable => 'Couldn\'t load the quota booster.';

  @override
  String ng_booster_active(String model, String effort) {
    return 'Using $model at $effort effort';
  }

  @override
  String ng_booster_active_reason(String window, String percent, String time) {
    return '$window: $percent% left, resets $time';
  }

  @override
  String ng_booster_returns_to(String model) {
    return 'Then back to $model';
  }

  @override
  String get ng_booster_not_run =>
      'The booster hasn\'t run on this gateway yet.';

  @override
  String get ng_booster_observe_note =>
      'Observe only: it logs what it would do and leaves the default model alone.';

  @override
  String get ng_booster_usage_stale =>
      'Usage data is missing or out of date, so no new boost will start.';

  @override
  String ng_booster_error(String message) {
    return 'Last run reported a problem: $message';
  }

  @override
  String get ng_booster_watched => 'Watched allowances';

  @override
  String get ng_booster_eligible => 'Ready';

  @override
  String ng_booster_left(String percent) {
    return '$percent% left';
  }

  @override
  String ng_booster_resets(String time) {
    return 'resets $time';
  }

  @override
  String get ng_booster_unknown => 'unknown';

  @override
  String get ng_booster_recent => 'Recent changes';

  @override
  String get ng_booster_event_start => 'Boosted';

  @override
  String get ng_booster_event_switch => 'Switched';

  @override
  String get ng_booster_event_revert => 'Restored';

  @override
  String get ng_booster_event_abandon => 'Kept your change';

  @override
  String get ng_booster_event_heal => 'Effort reapplied';

  @override
  String get ng_booster_event_would => 'Would boost';

  @override
  String get ng_booster_event_error => 'Problem';

  @override
  String get ng_boosterhost_title => 'Quota booster';

  @override
  String get ng_boosterhost_intro =>
      'Installs the quota booster on this gateway\'s server over SSH, the same way Server maintenance updates the group-chat Core. It runs every 5 minutes, starts in observe mode, and only changes the default model after you switch it on. The allowances it watches are set in its settings file on the server.';

  @override
  String get ng_boosterhost_card_body =>
      'Uses subscription allowances that are about to reset. Install, update or switch it on over SSH.';

  @override
  String get ng_boosterhost_open => 'Set up';

  @override
  String get ng_boosterhost_not_checked =>
      'Not checked yet. Check connects over SSH and changes nothing.';

  @override
  String get ng_boosterhost_check => 'Check server';

  @override
  String get ng_boosterhost_install => 'Install';

  @override
  String get ng_boosterhost_update => 'Update';

  @override
  String get ng_boosterhost_activate => 'Switch on';

  @override
  String get ng_boosterhost_activate_title => 'Switch the booster on?';

  @override
  String get ng_boosterhost_activate_body =>
      'From now on the server changes its own default model while an allowance is about to reset, and changes it back afterwards. You can pause it on the Models page.';

  @override
  String get ng_boosterhost_remove => 'Remove';

  @override
  String get ng_boosterhost_remove_title => 'Remove the quota booster?';

  @override
  String get ng_boosterhost_remove_body =>
      'Any active boost is undone first, so the default model goes back to what it was. Its settings and change log stay on the server.';

  @override
  String ng_boosterhost_installed(String version) {
    return 'Installed: $version';
  }

  @override
  String get ng_boosterhost_not_installed => 'Not installed';

  @override
  String ng_boosterhost_update_available(String version) {
    return 'An update is available ($version).';
  }

  @override
  String get ng_boosterhost_unmanaged =>
      'A copy that Ares didn\'t install is there. Installing replaces it and keeps the old copy on the server.';

  @override
  String ng_boosterhost_schedule(String state) {
    return 'Schedule: $state';
  }

  @override
  String get ng_boosterhost_sched_loaded => 'runs every 5 minutes';

  @override
  String get ng_boosterhost_sched_stopped => 'installed but not running';

  @override
  String get ng_boosterhost_sched_missing => 'not set up';

  @override
  String get ng_boosterhost_sched_unsupported =>
      'this server has neither launchd nor systemd';

  @override
  String ng_boosterhost_mode(String mode) {
    return 'Mode: $mode';
  }

  @override
  String get ng_boosterhost_mode_active => 'Active';

  @override
  String ng_boosterhost_rules(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Watching $count allowances',
      one: 'Watching 1 allowance',
      zero: 'No allowances watched',
    );
    return '$_temp0';
  }

  @override
  String get ng_boosterhost_no_rules =>
      'Add rules to ~/.hermes/plugin-data/model-booster/settings.json on the server to choose which allowances it watches.';

  @override
  String ng_boosterhost_main_model(String model) {
    return 'Default model: $model';
  }

  @override
  String get ng_boosterhost_working => 'Working on the server…';

  @override
  String get ng_boosterhost_done => 'Done.';

  @override
  String get ng_boosterhost_err_connect =>
      'Couldn\'t connect over SSH. Check the host, port, username, password and fingerprint.';

  @override
  String get ng_boosterhost_err_details =>
      'Those SSH details aren\'t valid. Check the host, username and fingerprint (SHA256:…).';

  @override
  String get ng_boosterhost_err_unreachable =>
      'The server didn\'t answer on that address and port.';

  @override
  String get ng_boosterhost_err_host_key =>
      'The server\'s host key doesn\'t match. Nothing was sent.';

  @override
  String get ng_boosterhost_err_receipt =>
      'The server\'s reply didn\'t match this request, so nothing is assumed. Check the server again.';

  @override
  String get ng_boosterhost_err_hermes =>
      'Hermes wasn\'t found in this account\'s home folder on the server.';

  @override
  String get ng_boosterhost_err_busy =>
      'Another booster change is running on the server. Try again in a moment.';

  @override
  String get ng_boosterhost_err_enable =>
      'The plugin was copied, but Hermes couldn\'t enable it.';

  @override
  String get ng_boosterhost_err_import =>
      'The plugin couldn\'t start with this server\'s Hermes Python. Nothing was changed.';

  @override
  String get ng_boosterhost_err_not_installed =>
      'The booster isn\'t installed on this server.';

  @override
  String get ng_boosterhost_err_settings =>
      'The booster\'s settings on the server aren\'t valid.';

  @override
  String ng_boosterhost_err_other(String code) {
    return 'The server couldn\'t finish this ($code).';
  }

  @override
  String get whats_new_538_quota_booster =>
      'Quota booster: your server can switch to a subscription model whose allowance is about to reset, run it at high effort until the allowance runs out or resets, then switch back. Set it up from More, then Server plugins, and watch or pause it on the Models page.';

  @override
  String get maint_queue_cta_run_when_idle => 'Run when idle';

  @override
  String get maint_queue_cta_cancel => 'Cancel queued update';

  @override
  String get maint_queue_confirm_title => 'Run update when idle?';

  @override
  String get maint_queue_confirm_body =>
      'Ares will check every 5 minutes and install the update once nothing is running (your gateway will restart briefly). If the update fails its check, it rolls back automatically. The queue expires after 7 days and removes itself afterwards.';

  @override
  String get maint_queue_confirm_cancel_title => 'Cancel queued update?';

  @override
  String get maint_queue_confirm_cancel_body =>
      'Remove the scheduled update job from your server? Nothing has been stopped or changed.';

  @override
  String get maint_queue_voice_checkbox =>
      'Also pause my idle Voice service when updating, then restart it afterwards';

  @override
  String get maint_queue_badge_waiting => 'Waiting for idle';

  @override
  String get maint_queue_badge_running => 'Updating now';

  @override
  String get maint_queue_badge_failed => 'Queued update failed';

  @override
  String get maint_queue_badge_expired => 'Queue expired';

  @override
  String get maint_queue_badge_cancelled => 'Queue cancelled';

  @override
  String get maint_queue_waiting_title => 'Waiting for the server to be idle';

  @override
  String get maint_queue_waiting_body =>
      'Your server is checking every 5 minutes and will install the update automatically once nothing is running, then remove this job.';

  @override
  String get maint_queue_running_body =>
      'Your server is idle and installing the update now. Check status again in a moment.';

  @override
  String maint_queue_last_checked(String time) {
    return 'Last checked: $time';
  }

  @override
  String maint_queue_waiting_reason(String reason) {
    return 'Waiting because: $reason';
  }

  @override
  String maint_queue_expires(String time) {
    return 'Expires: $time';
  }

  @override
  String get maint_queue_outcome_done =>
      'The queued update finished automatically and removed its scheduled job.';

  @override
  String maint_queue_outcome_failed(String reason) {
    return 'The queued update stopped and removed its scheduled job. $reason';
  }

  @override
  String get maint_queue_outcome_expired =>
      'The queued update expired after 7 days without finding an idle window and removed its scheduled job. Nothing was changed.';

  @override
  String get maint_queue_outcome_cancelled =>
      'The queued update was cancelled and its scheduled job was removed. Nothing was changed.';

  @override
  String get maint_queue_details_state => 'Queue state';

  @override
  String get whats_new_539_run_when_idle =>
      'Server maintenance can now wait and install the group-chat update automatically once your server has nothing running.';

  @override
  String get ng_sidebar_shortcuts_title => 'Sidebar shortcuts';

  @override
  String get ng_sidebar_shortcuts_subtitle =>
      'Choose the four shortcuts above More and Settings. You can also long-press a shortcut in the sidebar.';

  @override
  String get ng_sidebar_shortcuts_change => 'Change shortcut';

  @override
  String get ng_sidebar_shortcuts_fixed =>
      'More and Settings always stay in the sidebar.';

  @override
  String get ng_sidebar_shortcuts_reset => 'Reset to default';

  @override
  String ng_sidebar_shortcuts_slot(int number) {
    return 'Shortcut $number';
  }

  @override
  String get ng_bubbles_setting_title => 'Separate bubble for each message';

  @override
  String get ng_bubbles_setting_subtitle =>
      'Show each message the assistant sends between tool calls in its own bubble, with its own Copy. Copy all stays in the reply\'s ⋯ menu.';

  @override
  String get ng_bubbles_copy_all => 'Copy all';

  @override
  String get ng_bubbles_more_actions => 'More actions';

  @override
  String get ng_bubbles_react => 'React';

  @override
  String get ng_bubbles_reaction_thumbs_up => 'Thumbs up';

  @override
  String get ng_bubbles_reaction_thumbs_down => 'Thumbs down';

  @override
  String get ng_bubbles_reaction_done => 'Done';

  @override
  String get ng_bubbles_reaction_looking => 'Looking at it';

  @override
  String get ng_bubbles_reaction_question => 'Question';

  @override
  String get whats_new_5310_sidebar_shortcuts =>
      'Choose what the sidebar shortcuts open, such as Kanban or Agents: long-press a shortcut, or go to Settings › Chat & sessions.';

  @override
  String get whats_new_5310_run_when_idle_sign_in =>
      'Run when idle now appears for servers whose dashboard needs sign-in.';

  @override
  String get whats_new_540_toolbar =>
      'Chat toolbar: choose which actions show as icons in Settings › Chat. Until you choose, they all sit in the menu; you can switch the old layout back on there too.';

  @override
  String get whats_new_540_push_previews =>
      'Server push notifications can show the start of a reply. Turn message previews off, or allow them on the lock screen, in Settings › Notifications.';

  @override
  String get whats_new_540_scroll =>
      'Replies no longer flicker while they stream, and a new reply stops at its first line with a Jump to latest button (Settings › Chat).';

  @override
  String get whats_new_540_bubbles =>
      'Optional separate bubble for each message in a reply (Settings › Appearance), and emoji reactions now sit behind one React button.';

  @override
  String get whats_new_540_read_aloud =>
      'Read aloud starts sooner on long replies, can be paused and resumed, highlights the sentence being read, and says why it failed.';

  @override
  String get whats_new_540_questions =>
      'Questions from Hermes stay on screen until you answer them, and subagent cards and Live workers no longer get stuck.';

  @override
  String get whats_new_540_render =>
      'Replies that only say [SILENT] are hidden. New switches for typeset maths and for session links in chat (Settings › Chat).';

  @override
  String get whats_new_540_look =>
      'New Match system accent, larger touch targets, an option to scale icons with text size, and you can rename saved gateways.';

  @override
  String get whats_new_540_tailnet =>
      'Connections that use built-in Tailscale now connect for chat and voice, and the Kanban unavailable notice can be dismissed or turned off.';

  @override
  String get whats_new_540_car =>
      'While your car is connected, replies reach it to be read aloud even when Ares is open on your phone (Settings › Notifications).';

  @override
  String get whats_new_541_server_update_retry =>
      'Server update: if your server gets busy just as an update is about to install, Ares now waits and tries again instead of stopping with an error.';

  @override
  String get room_tasks_open => 'Group tasks';

  @override
  String get room_tasks_title => 'Tasks in this group';

  @override
  String get room_tasks_section_open => 'In progress';

  @override
  String get room_tasks_assign => 'Assign to';

  @override
  String get room_tasks_reassign => 'Reassign to';

  @override
  String get room_tasks_reassign_running =>
      'This task is running. Reassigning stops the current agent\'s work on it and hands the task to the new agent.';

  @override
  String get room_tasks_delete_running =>
      'This task is running. Deleting it stops the current agent\'s work and permanently removes the task.';

  @override
  String room_tasks_assigned_to(String name) {
    return 'Assigned to $name';
  }

  @override
  String room_tasks_assigned_ok(String name) {
    return 'Now assigned to $name.';
  }

  @override
  String get room_tasks_no_agents =>
      'No other agents in this group can take this task';

  @override
  String get room_tasks_block_reason => 'Why it\'s blocked';

  @override
  String get room_tasks_no_reason => 'No reason was given.';

  @override
  String get room_tasks_note_hint => 'Your resolution or decision';

  @override
  String room_tasks_note_hint_for(String name) {
    return 'Your resolution or decision for $name';
  }

  @override
  String get room_tasks_note_explain =>
      'Your answer is added to the task. The assigned agent reads it when the task resumes.';

  @override
  String get room_tasks_blocked_unassigned =>
      'Nobody is assigned. Assign an agent so your answer reaches someone.';

  @override
  String get room_tasks_send_only => 'Send, keep blocked';

  @override
  String get room_tasks_send_unblock => 'Send and unblock';

  @override
  String get room_tasks_unblock => 'Unblock';

  @override
  String get room_tasks_unblocked => 'Unblocked.';

  @override
  String room_tasks_sent_only(String name) {
    return 'Sent to $name. The task is still blocked.';
  }

  @override
  String get room_tasks_sent_only_unassigned =>
      'Added to the task. It is still blocked.';

  @override
  String room_tasks_sent_unblocked(String name) {
    return 'Sent to $name and unblocked.';
  }

  @override
  String get room_tasks_sent_unblocked_unassigned =>
      'Added to the task and unblocked.';

  @override
  String get room_tasks_sent_not_unblocked =>
      'Your answer was saved, but the task could not be unblocked. Tap again to retry; it will not be sent twice.';

  @override
  String get room_tasks_no_longer_blocked =>
      'This task is no longer blocked. Nothing was sent.';

  @override
  String get room_tasks_action_failed =>
      'That didn\'t work. Nothing was changed.';

  @override
  String get whats_new_550_group_tasks =>
      'Group tasks: tap the tasks button at the top of a group chat to see every task and who has it. Blocked tasks show in red, and you can answer and unblock them right there. You can also assign or reassign agents.';

  @override
  String get whats_new_551_tailscale =>
      'Built-in Tailscale: if the first check of your server fails, Ares keeps this device\'s place in your tailnet, so trying again no longer needs a new auth key. The connection also stays up while Ares is in the background, and a refused auth key now says so.';

  @override
  String get whats_new_556_groups_models =>
      'Group chats open without waiting for optional details, and accepted messages appear immediately. Enter a custom model ID in either picker style. Also includes project-grouped chats, queued attachments and settings backup.';

  @override
  String get whats_new_555_reliability =>
      'Send prompts without waiting to prepare your next draft, with safer recovery after refusals. Quieter process reports, incremental chat rendering and fewer repeated notifications; all earlier features remain.';

  @override
  String get whats_new_554_commands =>
      'Slash commands: /discard resolves turns lost during a Hermes restart without sending them again, /queue uses the shared server queue, and more composer shortcuts open Clear, Retry, Compress, History, Export, Branch, Rewind and Checkpoints.';

  @override
  String get whats_new_552_first_run =>
      'Guided first run: choose where Hermes runs, install it on a computer over SSH or with a command or QR code, then connect Nous Portal and set up your first agent.';

  @override
  String get whats_new_552_existing =>
      'Safe setup: if Hermes is already installed, Ares leaves it alone — no reinstall, password change or restart. Your agent\'s existing SOUL is preserved too.';

  @override
  String get whats_new_552_nous =>
      'Nous sign-in now refreshes when you return from the browser, without restarting Ares. Desktop setup uses the system browser and Copy instead of a phone share sheet.';

  @override
  String get whats_new_552_delete_tasks =>
      'Group tasks: delete a task from its menu, with confirmation and a warning if it is still running.';

  @override
  String get whats_new_550_asks_you =>
      'Mentions: agent @names in a chat are highlighted, and a reply that asks you something or is waiting on your decision is marked \"Asking you\". You can turn the mark off in Settings.';

  @override
  String get whats_new_550_groups_profiles =>
      'Groups: a group that belongs to another profile on your server, such as one made in the Hermes desktop app, now shows in your groups list.';

  @override
  String get whats_new_550_local_hermes =>
      'Local Hermes (experimental): Hermes can now run on this device, with no server to set up. Open Local Hermes in Settings to start it.';

  @override
  String get ng_message_asks_you => 'Asking you';

  @override
  String get ng_asks_you_highlight => 'Highlight messages that ask you';

  @override
  String get ng_asks_you_highlight_summary =>
      'Marks a reply that needs a decision or is waiting on you.';

  @override
  String get ng_fr_tagline =>
      'Your Hermes agent, on this device and everywhere you work.';

  @override
  String get ng_fr_get_started => 'Get started';

  @override
  String get ng_fr_existing => 'I already run Hermes';

  @override
  String get ng_fr_welcome_footnote =>
      'Ares is an independent app for Hermes Agent by Nous Research.';

  @override
  String get ng_fr_where_title => 'Where should Hermes run?';

  @override
  String get ng_fr_where_body =>
      'Hermes is the agent and Ares is how you talk to it. You can add more places later.';

  @override
  String get ng_fr_where_phone => 'On this phone';

  @override
  String get ng_fr_where_phone_body =>
      'Private and works offline. Add Nous Portal for tools and larger models.';

  @override
  String get ng_fr_where_computer => 'On my computer';

  @override
  String get ng_fr_where_computer_body =>
      'Install Hermes on your Mac, Linux or Windows computer. Ares can do it for you over SSH.';

  @override
  String get ng_fr_where_server => 'It\'s already running';

  @override
  String get ng_fr_where_server_body =>
      'Connect to Hermes on a server, over Tailscale or at an HTTPS address.';

  @override
  String get ng_fr_install_title => 'Install Hermes on your computer';

  @override
  String get ng_fr_tab_ssh => 'Install for me';

  @override
  String get ng_fr_tab_command => 'Command';

  @override
  String get ng_fr_tab_qr => 'QR code';

  @override
  String get ng_fr_ssh_body =>
      'Ares signs in to your Mac or Linux computer over SSH, runs the official Hermes installer and sets up sign-in for this phone. It takes about five minutes.';

  @override
  String get ng_fr_ssh_mac =>
      'Mac: turn on Remote Login in System Settings, General, Sharing.';

  @override
  String get ng_fr_ssh_linux =>
      'Linux: the SSH server must be running. Windows: use the command instead.';

  @override
  String get ng_fr_ssh_button => 'Install over SSH';

  @override
  String get ng_fr_ssh_dialog_body =>
      'Sign in with the username and password you use on that computer. Ares uses the password once and never saves it.';

  @override
  String get ng_fr_ssh_host_helper =>
      'The computer\'s name or local address, such as 192.168.1.20 or my-mac.local.';

  @override
  String get ng_fr_step_connecting => 'Connecting over SSH';

  @override
  String get ng_fr_step_checking => 'Checking for Hermes';

  @override
  String get ng_fr_step_installing => 'Installing Hermes (a few minutes)';

  @override
  String get ng_fr_step_sign_in => 'Setting up sign-in for this phone';

  @override
  String get ng_fr_step_opening => 'Starting Hermes for your network';

  @override
  String ng_fr_ssh_done(String host) {
    return 'Hermes is installed and running on $host.';
  }

  @override
  String get ng_fr_ssh_connect => 'Connect to it';

  @override
  String get ng_fr_ssh_log =>
      'Details are in ~/.hermes/logs/ares-install.log on that computer.';

  @override
  String get ng_fr_err_unsupported_os =>
      'Ares can install over SSH on a Mac or Linux. On Windows, use the command instead.';

  @override
  String get ng_fr_err_no_git =>
      'That computer needs Git first. On a Mac, run xcode-select --install. On Linux, install the git package.';

  @override
  String get ng_fr_err_no_curl => 'That computer needs curl first.';

  @override
  String get ng_fr_err_download =>
      'Couldn\'t download the Hermes installer. Check that computer\'s internet connection.';

  @override
  String get ng_fr_err_install => 'The Hermes installer stopped with an error.';

  @override
  String get ng_fr_err_listen =>
      'Hermes is installed but isn\'t answering yet. Wait a minute, then search your network.';

  @override
  String get ng_fr_err_generic =>
      'Something went wrong on that computer. Nothing more was changed.';

  @override
  String get ng_fr_cmd_posix => 'Mac or Linux';

  @override
  String get ng_fr_cmd_windows => 'Windows';

  @override
  String get ng_fr_cmd_step1_terminal => '1. Open Terminal and run:';

  @override
  String get ng_fr_cmd_step1_powershell => '1. Open PowerShell and run:';

  @override
  String get ng_fr_cmd_step2 => '2. Let this phone reach it:';

  @override
  String get ng_fr_cmd_step3 =>
      '3. Keep this screen open. Ares looks for Hermes on your Wi-Fi.';

  @override
  String get ng_fr_cmd_share => 'Send to my computer';

  @override
  String ng_fr_share_text(String command, String expose, String url) {
    return 'Install Hermes Agent:\n$command\n\nThen let your phone reach it:\n$expose\n\nGuide: $url';
  }

  @override
  String get ng_fr_qr_body =>
      'Scan this with the computer or tablet you want to set up. It opens the Hermes install guide.';

  @override
  String get ng_fr_searching => 'Looking for Hermes on your network…';

  @override
  String get ng_fr_found => 'Found Hermes';

  @override
  String get ng_fr_search_again => 'Search again';

  @override
  String get ng_fr_not_found_hint =>
      'Not found yet? Check the phone and computer are on the same Wi-Fi.';

  @override
  String get ng_fr_nous_title => 'Sign in to Nous Portal';

  @override
  String get ng_fr_nous_body =>
      'One sign-in gives this Hermes the Nous Portal models and tools. New to Nous? Create an account, then choose a plan or add credits on the Portal.';

  @override
  String get ng_fr_nous_sign_in => 'Sign in with Nous';

  @override
  String get ng_fr_nous_plans => 'Plans and credits';

  @override
  String get ng_fr_nous_other => 'Use another provider';

  @override
  String get ng_fr_nous_done => 'Signed in to Nous Portal';

  @override
  String get ng_fr_nous_checking => 'Checking your Nous sign-in…';

  @override
  String get ng_fr_agent_title => 'Set up your first agent';

  @override
  String get ng_fr_agent_name => 'Name';

  @override
  String get ng_fr_agent_purpose => 'What should your agent help you with?';

  @override
  String get ng_fr_agent_hint =>
      'For example research, coding or planning your week.';

  @override
  String get ng_fr_agent_chip_research => 'Research';

  @override
  String get ng_fr_agent_chip_coding => 'Coding';

  @override
  String get ng_fr_agent_chip_planning => 'Planning my week';

  @override
  String get ng_fr_agent_chip_writing => 'Writing';

  @override
  String get ng_fr_agent_chip_home => 'Home and family';

  @override
  String get ng_fr_agent_save => 'Save and continue';

  @override
  String get ng_fr_agent_failed =>
      'Hermes didn\'t save this. You can change it later in Agents.';

  @override
  String get ng_fr_done_title => 'You\'re all set';

  @override
  String ng_fr_done_body(String name) {
    return 'Say hello to $name. Add computers, providers and agents any time from More.';
  }

  @override
  String get ng_fr_done_notifications => 'Allow notifications';

  @override
  String get ng_fr_done_notifications_body =>
      'Hear when a task finishes or your agent needs an answer.';

  @override
  String get ng_fr_done_notifications_on => 'Notifications are on';

  @override
  String get ng_fr_done_start => 'Start chatting';

  @override
  String get ng_fr_err_library =>
      'That computer is missing a system library Hermes needs. The log on that computer names the package to install. Then try again.';

  @override
  String get ng_fr_nous_on_computer =>
      'This computer is reached over your network without HTTPS, so Ares can\'t run the Nous sign-in from here. Run this on that computer, then check again:';

  @override
  String get ng_fr_nous_check_again => 'Check again';

  @override
  String get ng_fr_highlight_chat =>
      'Chat, talk and set up routines from this device';

  @override
  String get ng_fr_highlight_places =>
      'Hermes on this device, your computer or a server';

  @override
  String get ng_fr_highlight_models =>
      'Nous Portal models, or bring your own provider';

  @override
  String ng_fr_ssh_existing(String host) {
    return 'Hermes is already on $host. Ares left it as it is: sign in with the details that computer already uses.';
  }

  @override
  String get ng_fr_err_existing_unreachable =>
      'Hermes is already on that computer, but this phone can\'t reach it. Ares won\'t change an existing Hermes: run hermes webapp --host 0.0.0.0 on it yourself, or use the Command tab.';

  @override
  String get ng_no_project => 'No project';

  @override
  String get ng_custom_model => 'Custom model';

  @override
  String get ng_custom_model_hint => 'Use a model ID the list doesn\'t show.';

  @override
  String get ng_custom_model_provider => 'Provider';

  @override
  String get ng_custom_model_id => 'Model ID';

  @override
  String get ng_custom_model_use => 'Use model';
}
