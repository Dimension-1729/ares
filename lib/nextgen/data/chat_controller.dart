// One open NextGen chat: the transcript from the dashboard's REST history,
// then the live session over `/api/ws` (tui_gateway/contracts/events.py).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show Random, max;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:uuid/uuid.dart';

import '../../core/composer/agent_mentions.dart';
import '../../core/bots/agent_activity.dart';

import '../../core/agent_browser/agent_browser_controller.dart';
import '../../core/agent_browser/agent_browser_platform.dart';
import '../../core/agent_browser/agent_browser_url.dart';
import '../../core/preview/gateway_html_preview_controller.dart';
import '../../core/models/attachment_draft.dart';
import '../../core/models/background_report.dart';
import '../../core/models/legacy_lcm_summary.dart';
import '../../core/models/session_timeline.dart';
import '../../core/models/slash_command.dart';
import '../../core/render/catalog_install.dart';
import '../../core/render/setup_beat.dart';
import '../../core/services/attachment_draft_service.dart';
import '../../core/services/chat_kanban_dock.dart';
import '../../core/services/clarify_attachment_owner.dart';
import '../../core/services/completion_cue_player.dart';
import '../../core/services/delegated_task_history.dart';
import '../../core/services/gateway_handshake.dart';
import '../../core/services/live_change_refresher.dart';
import '../../core/services/remote_workspace.dart';
import '../../core/services/system_sleep_gate.dart';
import '../../core/services/composer_draft_store.dart';
import '../../core/services/connection_mutation_barrier.dart';
import '../../core/services/prepared_image_store.dart';
import '../../core/services/slash_command_errors.dart';
import '../../core/services/ws_client.dart';
import '../../core/composer/composer_commands.dart';
import '../../core/composer/failure_recovery.dart';
import '../../core/history/canonical_rewind.dart'
    show rewindFencesUnknownReason, rewindTargetUnsavedReason;
import '../../core/history/rewind_submit.dart'
    show
        RewindHistory,
        RewindPlan,
        buildRewindParams,
        isRejectedDeepTruncatePayload,
        stripRejectedDeepTruncate;
import '../../core/composer/regenerate.dart';
import 'agent_activity_feed.dart';
import 'history_rows.dart';
import 'nextgen_gateway.dart';
import 'shared_chat_bridge.dart';
import 'shared_chat_bridge_strings.dart';
import 'session_control.dart';
import 'silent_reply.dart';
import 'slash_exec.dart';
import 'phone_tool_requests.dart';
import 'reply_segments.dart';
import '../nextgen_l10n.dart';
import '../nextgen_preferences.dart';

part 'inline_bot_turns.dart';
part 'shared_chat_bridge_turns.dart';

/// The gateway outcome for a per-chat model pick.
sealed class NgModelSwitchResult {
  const NgModelSwitchResult();
}

class NgModelSwitchDone extends NgModelSwitchResult {
  final String? resolvedModel;
  final Map<String, dynamic>? info;
  const NgModelSwitchDone({this.resolvedModel, this.info});
}

class NgModelSwitchDeferred extends NgModelSwitchResult {
  final String? resolvedModel;
  final Map<String, dynamic>? info;
  const NgModelSwitchDeferred({this.resolvedModel, this.info});
}

class NgModelSwitchNeedsConfirmation extends NgModelSwitchResult {
  final String message;
  const NgModelSwitchNeedsConfirmation(this.message);
}

class NgModelSwitchFailed extends NgModelSwitchResult {
  final String message;
  final bool clearConfirmation;
  const NgModelSwitchFailed(this.message, {this.clearConfirmation = true});
}

/// One tool call inside a reply.
class NgTool {
  final String id;
  String name;
  String? detail;
  bool running;
  String? summary;
  double? durationSeconds;
  String? input;
  String? output;
  bool failed;

  /// When the call started and finished, for the row's timestamp.
  DateTime? startedAt;
  DateTime? finishedAt;

  /// How much of its reply's text came before this call: where the reply
  /// splits into separate bubbles ([NgAssistantItem.addTool]).
  int? replyTextOffset;

  /// Durable `messages.id` of the stored `role == 'tool'` row behind [output].
  int? rowId;

  /// True when the stored output arrived as a preview or was slimmed locally
  /// and can be fetched in full via `GET /api/sessions/{id}/messages/{rowId}`.
  bool truncated;
  int? contentBytes;
  int? contentChars;

  /// True once the full, untruncated output was fetched on demand.
  bool fullLoaded;
  bool loadingFull;
  String? fullLoadError;

  NgTool({
    required this.id,
    required this.name,
    this.detail,
    this.running = false,
    this.summary,
    this.durationSeconds,
    this.input,
    this.output,
    this.failed = false,
    this.startedAt,
    this.finishedAt,
    this.rowId,
    this.truncated = false,
    this.contentBytes,
    this.contentChars,
    this.fullLoaded = false,
    this.loadingFull = false,
    this.fullLoadError,
  });
}

/// Kyllene's inline limit: anything larger than this goes over HTTP to the
/// gateway's upload instead of inside one WebSocket message.
const ngMaxInlineAttachmentBytes = 12 * 1000 * 1000;

/// The folder under the managed files' home that uploads wait in.
const ngUploadsFolder = '.ares-uploads';

final _unsafeEdgeCharsRe = RegExp(r'^[ .]+|[ .]+$');
final _trailingEdgeCharsRe = RegExp(r'[ .]+$');
final _dosDevicePortRe = RegExp(r'^(COM|LPT)[1-9]$');
final _fileRefLineRe = RegExp(r'^\s*@file:(\S.*)$');
final _leadingBracketsRe = RegExp(r'^\[+');
final _trailingBracketsRe = RegExp(r'\]+$');
final _systemLabelPrefixRe = RegExp(r'^(IMPORTANT|System|SYSTEM|NOTE)\s*:\s*');
final _jsonRpcPrefixRe = RegExp(r'^JsonRpcError\([^)]*\): ');
final _trailingPathSlashRe = RegExp(r'[/\\]+$');

/// [name] as one path segment the gateway finds again: no folders, no `..`,
/// no characters `file.attach` expands or its path checks turn down.
String ngSafeUploadName(String name) {
  final base = name.split('/').last.split(r'\').last;
  var cleaned = base
      .split('')
      .where((c) {
        final unit = c.codeUnitAt(0);
        return unit >= 0x20 && unit != 0x7f && !'<>:"|?*\$%'.contains(c);
      })
      .join()
      .replaceAll(_unsafeEdgeCharsRe, '');
  if (cleaned.isEmpty) cleaned = 'attachment';
  if (cleaned.length > 200) {
    cleaned = cleaned.substring(0, 200).replaceAll(_trailingEdgeCharsRe, '');
  }
  const devices = {'CON', 'PRN', 'AUX', 'NUL'};
  final stem = cleaned.split('.').first.toUpperCase();
  final device = devices.contains(stem) || _dosDevicePortRe.hasMatch(stem);
  return device ? '_$cleaned' : cleaned;
}

/// Separates a prompt's `@file:` attachment lines from its text.
(String, List<String>) splitFileRefs(String text) {
  final files = <String>[];
  final kept = <String>[];
  for (final line in text.split('\n')) {
    final match = _fileRefLineRe.firstMatch(line);
    if (match == null) {
      kept.add(line);
      continue;
    }
    var ref = match.group(1)!.trim();
    if (ref.length > 1 && ref.startsWith('`') && ref.endsWith('`')) {
      ref = ref.substring(1, ref.length - 1);
    }
    files.add(ref.split('/').last);
  }
  return (kept.join('\n').trim(), files);
}

/// Rows per history page, as Kyllene's `HISTORY_PAGE`.
const ngHistoryPage = 60;

/// Tool input/output kept per call; the view shows 4000 characters, so
/// multi-megabyte outputs need not sit in memory.
const ngStoredToolChars = 16000;

String? ngCapStored(String? text) =>
    text == null || text.length <= ngStoredToolChars
    ? text
    : '${text.substring(0, ngStoredToolChars)}…';

/// Bounds JSON serialization: compact-encode first, and only pretty-print
/// when the result fits the cap. Avoids formatting multi-MB maps on the UI
/// thread just to immediately truncate them.
String? ngBoundedToolJson(String? text, Object? value) {
  if (text != null) return text;
  if (value == null) return null;
  final compact = jsonEncode(value);
  if (compact.length > ngStoredToolChars) return compact;
  return const JsonEncoder.withIndent('  ').convert(value);
}

/// A full page starts mid-turn more often than not: drop the rows before its
/// first prompt so the turn shows whole once the next page brings them.
/// A page that is all one turn stays as it is.
List<Map<String, dynamic>> ngFromFirstTurn(List<Map<String, dynamic>> page) {
  final first = page.indexWhere((r) => r['role']?.toString() == 'user');
  return first <= 0 ? page : page.sublist(first);
}

sealed class NgItem {
  final String key;
  NgItem(this.key);
}

class NgUserItem extends NgItem {
  String text;
  final DateTime? time;

  /// Sent while the agent worked: steered into the running turn.
  final bool steered;

  /// Sent but the gateway hasn't confirmed it yet / refused it.
  bool pending;
  String? failure;

  /// Files sent with the prompt (kept until it is accepted, for Retry).
  final List<AttachmentDraft> attachments;

  /// Names of files a stored prompt referenced (`@file:` lines).
  final List<String> files;

  /// Original prompt refs before filename-only display projection.
  final String? fileReferenceText;

  /// Client-generated UUID for `prompt.submit` idempotency on modern gateways.
  String? submissionId;
  bool recoverInComposer = false;
  final String? composerImageText;

  /// The model-facing prompt when the bubble shows something else: a
  /// command's send/skill directive shows its `display` line in [text] and
  /// submits this. Null when [text] is what was sent.
  final String? sentText;

  /// Extra `prompt.submit` params (a regenerate's truncation target, a
  /// voice-live delegation's surface and context), sent again unchanged
  /// with the same submission id when the send is retried.
  final Map<String, Object> promptParams;

  /// The saved row behind a stored prompt (the gateway's `row_id`): the
  /// durable address an edit or restore cuts at. Null for a prompt of this
  /// visit, until history covers it.
  final int? rowId;

  /// True when the stored prompt was truncated and can be fetched in full.
  bool truncated;
  int? contentBytes;
  int? contentChars;
  bool fullLoaded;
  bool loadingFull;
  String? fullLoadError;

  NgUserItem(
    super.key,
    this.text, {
    this.rowId,
    this.time,
    this.steered = false,
    this.pending = false,
    this.attachments = const [],
    this.files = const [],
    this.fileReferenceText,
    this.submissionId,
    this.composerImageText,
    this.sentText,
    this.promptParams = const {},
    this.truncated = false,
    this.contentBytes,
    this.contentChars,
    this.fullLoaded = false,
    this.loadingFull = false,
    this.fullLoadError,
  });
}

/// Where an edit or restore of a stored turn cuts
/// ([NgChatController.rewindTargetFor]): the durable row (null is Desktop's
/// plain resubmit), whether later user turns are archived, the turn's place
/// among the user turns, and the transcript's newest row.
typedef NgRewindTarget = ({
  int? rowId,
  bool laterTurns,
  int ordinal,
  int? maxRowId,
});

/// What [NgChatController.retryLast] did.
enum NgRetryResult {
  /// Nothing to retry (or the chat closed).
  nothing,

  /// An unaccepted submission went again under its submission id.
  resent,

  /// An accepted turn was regenerated in place.
  regenerated,

  /// An accepted turn with no durable row to replace: nothing was sent.
  notFound,

  /// The send failed; the transcript is as it was.
  failed,
}

/// A `/command` run on the gateway and what it answered: shown under the
/// command, local to this view, never part of the stored transcript.
class NgCommandItem extends NgItem {
  /// The command as typed (`/title Trip`).
  final String command;
  final DateTime time;

  /// The gateway's output (with any warning or notice), or why it failed.
  String output = '';
  bool running = true;
  bool failed = false;
  bool expanded = true;

  NgCommandItem(super.key, this.command, {required this.time});
}

class NgAssistantItem extends NgItem {
  String _text = '';

  /// The whole turn's text. Tool calls remember where in it they came
  /// ([NgTool.replyTextOffset]); a rewrite keeps those places on the text
  /// around them.
  String get text => _text;
  set text(String value) {
    final old = _text;
    _text = value;
    if (tools.isNotEmpty) ngRemapToolOffsets(tools, old, value);
  }

  /// Adds [tool] where the text has got to, so the reply can be shown as
  /// one bubble per message between tool calls.
  void addTool(NgTool tool) {
    tool.replyTextOffset = _text.length;
    tools.add(tool);
  }

  String reasoning = '';
  final List<NgTool> tools = [];
  bool open;
  DateTime? time;
  int? inputTokens;
  int? outputTokens;

  /// Durable `messages.id` when an aggregated assistant row arrived truncated.
  int? truncatedRowId;
  String? _truncatedSegment;
  bool truncated = false;
  int? contentBytes;
  int? contentChars;
  bool fullLoaded = false;
  bool loadingFull = false;
  String? fullLoadError;

  NgAssistantItem(super.key, {this.open = true, this.time});

  bool get isEmpty => text.isEmpty && reasoning.isEmpty && tools.isEmpty;
}

/// One human prompt entry in the unified conversation timeline (server-backed
/// when `/api/sessions/{id}/timeline` is available, otherwise derived from
/// currently loaded [NgUserItem]s).
class NgTimelinePrompt {
  final String? itemKey;
  final int? rowId;
  final String preview;
  final double? timestamp;

  const NgTimelinePrompt({
    this.itemKey,
    this.rowId,
    required this.preview,
    this.timestamp,
  });

  bool get isLoaded => itemKey != null;
}

class NgNoticeItem extends NgItem {
  final String text;
  final bool error;
  DateTime? time;
  NgNoticeItem(super.key, this.text, {this.error = false, this.time});
}

/// What a collapsed system card is about.
enum NgSystemKind { task, process, note, summary }

/// Background results and runtime notices the agent receives as messages:
/// a finished background process, a delegated-task batch, a model fallback.
/// They are long and meant for the model, so they show collapsed.
class NgSystemItem extends NgItem {
  final NgSystemKind kind;
  final String body;
  final String? summary;
  final bool hasIssues;
  bool expanded = false;
  DateTime? time;
  NgSystemItem(
    super.key, {
    required this.kind,
    required this.body,
    this.summary,
    this.hasIssues = false,
  });

  /// One line for the collapsed card: the server's summary, else the first
  /// line of the body without its bracketed label.
  String get preview {
    final given = summary?.trim() ?? '';
    if (given.isNotEmpty) return given;
    for (final raw in body.split('\n')) {
      var line = raw.trim();
      if (line.isEmpty) continue;
      line = line
          .replaceFirst(_leadingBracketsRe, '')
          .replaceFirst(_trailingBracketsRe, '')
          .replaceFirst(_systemLabelPrefixRe, '')
          .trim();
      if (line.isEmpty) continue;
      return line.length > 160 ? '${line.substring(0, 160)}…' : line;
    }
    return '';
  }
}

/// Classifies a history row (or a live notice) that the agent, not the
/// person, wrote: a collapsed card, or null when it is ordinary text.
NgSystemItem? ngSystemItemFor(String key, Map<String, dynamic> row) {
  final report = BackgroundReport.fromMessage(row);
  if (report != null) {
    // LCM context summaries get their own collapsed "Summary" card.
    final isLcm =
        report.kind == BackgroundReportKind.task &&
        LegacyLcmSummary.matches(report.body);
    return NgSystemItem(
      key,
      kind: isLcm
          ? NgSystemKind.summary
          : report.kind == BackgroundReportKind.process
          ? NgSystemKind.process
          : NgSystemKind.task,
      body: report.body,
      summary: report.summary,
      hasIssues: report.hasIssues,
    );
  }
  return null;
}

/// Short notices stay a centred line; long or multi-line ones collapse.
bool ngNoticeIsLong(String text) =>
    text.length > 160 || text.trim().contains('\n');

/// What [NgChatController.runDedicated] did: the card it answered under,
/// and the live session to watch when it requested a handoff.
class NgDedicatedResult {
  const NgDedicatedResult(this.card, {this.handoffSession});

  final NgCommandItem card;
  final String? handoffSession;
}

/// A queued prompt, sent when the running turn ends.
class NgQueued {
  final String key;
  final String text;

  /// What to show instead of [text] (a command's send/skill directive).
  final String? display;

  /// Prepared local attachments staged with this queued prompt.
  final List<AttachmentDraft> attachments;

  /// Raw composer text captured alongside [attachments] for image-journal
  /// recovery parity when the entry drains.
  final String? composerImageText;

  NgQueued(
    this.key,
    this.text, {
    this.display,
    this.attachments = const [],
    this.composerImageText,
  });
}

/// What running a typed command came to (see [NgChatController.runCommand]).
enum NgCommandResult {
  /// The gateway ran it; its answer is on the card.
  done,

  /// It became a prompt (a send/skill directive), sent or queued.
  sentAsPrompt,

  /// The gateway handed text back for the composer ([NgCommandOutcome.text]).
  prefill,

  /// The gateway refused it before running anything.
  refused,

  /// It could not run (not sent, or the gateway answered with an error).
  failed,

  /// Sent, but no reply came back: it may still be running.
  deliveryUnknown,

  /// This connection has no `slash.exec`: nothing ran, send it as a prompt.
  unsupported,
}

class NgCommandOutcome {
  const NgCommandOutcome(this.result, {this.text = '', this.item});
  final NgCommandResult result;

  /// The prefill text.
  final String text;

  /// The command's card, when it has one.
  final NgCommandItem? item;

  /// The draft should come back: nothing ran, or it may not have.
  bool get keepsDraft =>
      result == NgCommandResult.refused ||
      result == NgCommandResult.failed ||
      result == NgCommandResult.deliveryUnknown ||
      result == NgCommandResult.unsupported;
}

/// Outcome of [NgChatController.undoLastTurn].
enum NgUndoStatus { undone, nothing, busy, unsupported, failed }

class NgUndoOutcome {
  const NgUndoOutcome(
    this.status, {
    this.removed = 0,
    this.prefillText,
    this.rollbackHint,
    this.message,
  });

  final NgUndoStatus status;
  final int removed;
  final String? prefillText;
  final String? rollbackHint;
  final String? message;
}

enum NgRequestKind { approval, clarify, secret, saveLogin, setupBeat }

class NgClarifyQuestion {
  final String? qid;
  final String question;
  final List<String> choices;
  final bool multiSelect;
  const NgClarifyQuestion(
    this.qid,
    this.question,
    this.choices,
    this.multiSelect,
  );
}

/// Something the agent is blocked on until the user answers.
class NgInputRequest {
  final NgServerRequest request;
  final NgRequestKind kind;
  final String title;
  final String body;
  final String? command;
  final List<String> choices;
  final List<NgClarifyQuestion> questions;
  final bool masked;

  /// The onboarding card, for [NgRequestKind.setupBeat].
  final SetupBeatRequest? setupBeat;

  NgInputRequest._(
    this.request, {
    required this.kind,
    required this.title,
    this.body = '',
    this.command,
    this.choices = const [],
    this.questions = const [],
    this.masked = true,
    this.setupBeat,
  });

  static List<String> _strings(Object? value) => value is List
      ? value
            .map((e) => e?.toString() ?? '')
            .where((e) => e.isNotEmpty)
            .toList()
      : const [];

  static NgInputRequest? parse(NgServerRequest request) {
    final p = request.params;
    String s(String key) => p[key]?.toString() ?? '';
    switch (request.method) {
      case 'client.tool':
        if (s('toolset') != PhoneToolRequestBroker.toolset) return null;
        final rawArgs = p['args'];
        final args = <String, Object?>{
          if (rawArgs is Map)
            for (final e in rawArgs.entries)
              if (e.key != '_timeout_ms') e.key.toString(): e.value,
        };
        return NgInputRequest._(
          request,
          kind: NgRequestKind.approval,
          title: ngL.ng_phone_use_approval_title,
          body: PhoneToolRequestBroker.describe(s('tool'), args),
          command: 'phone_${s('tool')}',
          choices: const ['once', 'deny'],
        );
      case 'approval':
        final offered = _strings(p['choices']);
        final choices = <String>{'once'};
        if (offered.isNotEmpty) {
          choices.addAll(offered);
        } else if (p['smart_denied'] != true && p['allow_session'] != false) {
          choices.add('session');
          if (p['allow_permanent'] != false) choices.add('always');
        }
        choices.add('deny');
        const order = ['once', 'session', 'always', 'deny'];
        final ordered = order.where(choices.contains).toList();
        final kind = s('kind');
        if (kind == 'access' || kind == 'network') {
          final description = s('description');
          final level = switch (s('access')) {
            'read' => ngL.ng_folder_read_only,
            'read_write' => ngL.ng_folder_read_write,
            _ => kind == 'access' ? ngL.ng_folder_access_unspecified : '',
          };
          final target = kind == 'access' ? s('path') : s('host');
          return NgInputRequest._(
            request,
            kind: NgRequestKind.approval,
            title: kind == 'access'
                ? ngL.ng_folder_access
                : ngL.ng_website_access,
            body: [
              if (description.isNotEmpty) description,
              if (level.isNotEmpty) level,
              ngL.ng_allow_until_sandbox_off,
            ].join('\n'),
            command: target,
            choices: ordered,
          );
        }
        return NgInputRequest._(
          request,
          kind: NgRequestKind.approval,
          title: ngL.ng_allow_this_command,
          body: s('description').isNotEmpty
              ? s('description')
              : s('tool_name').isNotEmpty
              ? ngL.ng_hermes_wants_to_run_this_with(s('tool_name'))
              : ngL.ng_hermes_wants_to_run_this,
          command: s('command'),
          choices: ordered,
        );
      case 'setup_beat':
        final card = SetupBeatRequest.parse(request.id, p);
        if (card == null) return null;
        return NgInputRequest._(
          request,
          kind: NgRequestKind.setupBeat,
          title: card.question,
          setupBeat: card,
        );
      case 'clarify':
        final batch = <NgClarifyQuestion>[];
        final raw = p['questions'];
        if (raw is List) {
          for (final q in raw) {
            if (q is! Map || q['qid'] == null) continue;
            batch.add(
              NgClarifyQuestion(
                q['qid'].toString(),
                q['question']?.toString() ?? '',
                _strings(q['choices']),
                q['multi_select'] == true,
              ),
            );
          }
        }
        if (batch.isEmpty && s('question').isNotEmpty) {
          batch.add(
            NgClarifyQuestion(
              null,
              s('question'),
              _strings(p['choices']),
              p['multi_select'] == true,
            ),
          );
        }
        if (batch.isEmpty) return null;
        return NgInputRequest._(
          request,
          kind: NgRequestKind.clarify,
          title: batch.length == 1
              ? ngL.ng_hermes_has_a_question
              : ngL.ng_hermes_has_questions,
          questions: batch,
        );
      case 'sudo':
        return NgInputRequest._(
          request,
          kind: NgRequestKind.secret,
          title: ngL.ng_password_for_sudo,
          body: ngL.ng_hermes_needs_your_sudo_password_to,
          command: s('command'),
        );
      case 'secret':
        return NgInputRequest._(
          request,
          kind: NgRequestKind.secret,
          title: s('env_var').isNotEmpty ? s('env_var') : ngL.ng_a_secret_value,
          body: s('prompt').isNotEmpty
              ? s('prompt')
              : ngL.ng_value_for(s('env_var')),
        );
      case 'vault.unlock_prompt':
        final name = s('display_name').isNotEmpty
            ? s('display_name')
            : s('backend').isNotEmpty
            ? s('backend')
            : ngL.ng_your_password_manager;
        return NgInputRequest._(
          request,
          kind: NgRequestKind.secret,
          title: ngL.ng_unlock(name),
          body: ngL.ng_hermes_needs_unlocked_to_sign_in(name),
        );
      case 'vault.code':
        final site = s('site');
        return NgInputRequest._(
          request,
          kind: NgRequestKind.secret,
          title: ngL.ng_sign_in_code,
          body: [
            site.isEmpty
                ? ngL.ng_enter_the_sign_in_code
                : ngL.ng_enter_the_sign_in_code_for(site),
            if (s('hint').isNotEmpty) s('hint'),
          ].join(' '),
          masked: false,
        );
      case 'vault.save_login':
        final site = s('site').isNotEmpty ? s('site') : s('origin');
        return NgInputRequest._(
          request,
          kind: NgRequestKind.saveLogin,
          title: site.isEmpty
              ? ngL.ng_save_a_login
              : ngL.ng_save_your_login(site),
          body: s('origin'),
        );
    }
    return null;
  }
}

/// Usage and cost for the chat (`session.usage`).
class NgUsage {
  final int input;
  final int output;
  final int reasoning;
  final int cacheRead;
  final double? cost;
  final int? contextUsed;
  final int? contextMax;
  final int? contextPercent;
  final int calls;
  final double? cacheHitPct;
  final double? avgTps;
  final int? compressions;
  final bool contextEstimated;
  const NgUsage({
    this.input = 0,
    this.output = 0,
    this.reasoning = 0,
    this.cacheRead = 0,
    this.cost,
    this.contextUsed,
    this.contextMax,
    this.contextPercent,
    this.calls = 0,
    this.cacheHitPct,
    this.avgTps,
    this.compressions,
    this.contextEstimated = false,
  });

  static int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  static int? _nonNegativeInt(Object? v) {
    if (v is! num || !v.isFinite) return null;
    final rounded = v.round();
    return rounded >= 0 ? rounded : null;
  }

  /// Complete readings clear an omitted deadline. A partial tick can move
  /// just the deadline without replacing any of the token or context figures.
  static DateTime? cacheDeadline(
    Map<Object?, Object?> payload,
    DateTime? previous,
  ) {
    final nested = payload['usage'];
    final reading = nested is Map ? nested : payload;
    final key = nested is Map ? 'cache_warm_until' : 'prompt_cache_warm_until';
    if (!reading.containsKey(key) &&
        reading[nested is Map ? 'calls' : 'api_calls'] == null) {
      return previous;
    }
    final seconds = reading[key];
    if (seconds is! num || !seconds.isFinite || seconds.abs() > 8640000000000) {
      return null;
    }
    return DateTime.fromMillisecondsSinceEpoch(
      (seconds * 1000).round(),
      isUtc: true,
    );
  }

  static NgUsage? parse(Object? raw) {
    if (raw is! Map) return null;
    final cost = raw['estimated_cost_usd'] ?? raw['cost_usd'] ?? raw['cost'];
    final used = _nonNegativeInt(raw['context_used'] ?? raw['context_tokens']);
    final rawMax = _nonNegativeInt(raw['context_max'] ?? raw['context_length']);
    final max = rawMax != null && rawMax > 0 ? rawMax : null;
    final percent = raw.containsKey('context_percent')
        ? _nonNegativeInt(raw['context_percent'])
        : null;
    return NgUsage(
      input: _i(raw['input_tokens'] ?? raw['input']),
      output: _i(raw['output_tokens'] ?? raw['output']),
      reasoning: _i(raw['reasoning_tokens'] ?? raw['reasoning']),
      cacheRead: _i(raw['cache_read_tokens'] ?? raw['cache_read']),
      cost: cost is num ? cost.toDouble() : double.tryParse('$cost'),
      contextUsed: used,
      contextMax: max,
      contextPercent: percent,
      calls: _i(raw['api_calls'] ?? raw['calls']),
      cacheHitPct:
          raw.containsKey('cache_hit_pct') && raw['cache_hit_pct'] is num
          ? (raw['cache_hit_pct'] as num).toDouble()
          : null,
      avgTps: raw.containsKey('avg_tps') && raw['avg_tps'] is num
          ? (raw['avg_tps'] as num).toDouble()
          : null,
      compressions:
          raw.containsKey('compressions') && raw['compressions'] is num
          ? (raw['compressions'] as num).toInt()
          : null,
      contextEstimated: raw['context_estimated'] == true,
    );
  }
}

class NgChatController extends ChangeNotifier
    implements NgTrackedChat, NgReplayCursorProvider, NgOwnedWorkProvider {
  NgChatController(
    this.gateway, {
    String? sessionId,
    this.title = '',
    String? workingDirectory,
    this.onCreated,
    this.onTurnFinished,
    this.inlineBotChild = false,
    this.dispatchInlineBotMentions = true,
    this.sendOwner,
    this.sendOwnerIdentity,
    this.receiveOwner,
    AttachmentDraftService? attachmentService,
    String? initialText,
    // Keep the public named argument while the mutable field stays private.
    // ignore: prefer_initializing_formals
  }) : _workingDirectory = workingDirectory,
       _imageEpoch = ConnectionMutationBarrier.capture(gateway.connection.id),
       _storedId = sessionId,
       draftKey = sessionId ?? ComposerDraftStore.newLocalKey(),
       attachmentService = attachmentService ?? AttachmentDraftService() {
    _initialText = initialText;
    _subs.add(gateway.events.listen(_onEvent));
    _subs.add(gateway.serverRequests.listen(_onServerRequest));
    _subs.add(gateway.reconnected.listen((_) => unawaited(_reattach())));
    // The socket is up (again): the dock may read the board now.
    _subs.add(gateway.reconnected.listen((_) => unawaited(kanban.refresh())));
    // Answered on another device, withdrawn, or no longer open per the server.
    _subs.add(gateway.withdrawnRequests.listen(forgetRequest));
    SystemSleepGate.instance.addListener(_onSleepGate);
    gateway.registerChat(this);
    _unregisterPreviewHandler = gateway.registerPreviewRequestHandler(
      _handlePreviewRequest,
    );
  }

  /// What Hermes last did with the browser on its own computer during this
  /// turn; null when it has not used it. Drives the Host browser bar.
  String? hostBrowserUse;

  /// Whether the Host browser bar belongs above the composer: Hermes used
  /// its browser this turn, the setting is on and the server can show it.
  bool get showsHostBrowserBar =>
      hostBrowserUse != null &&
      nextGenHostBrowserInChat.value &&
      gateway.hostBrowserAvailable == true;

  /// The Hermes tools that drive the host's own browser. `browser_exec` and
  /// `browser_vault` belong to a different browser.
  static bool isHostBrowserTool(String name) =>
      name.startsWith('browser_') &&
      name != 'browser_exec' &&
      name != 'browser_vault';

  void _noteHostBrowserUse(String name, String detail) {
    if (!isHostBrowserTool(name)) return;
    hostBrowserUse = detail.trim();
    if (!nextGenHostBrowserInChat.value) return;
    if (gateway.hostBrowserAvailable == true) return;
    unawaited(
      gateway.probeHostBrowser().then((ok) {
        if (ok && !_disposed) _changedNow();
      }),
    );
  }

  /// Per-chat live Agent Browser controller (one page per chat).
  late final AgentBrowserController agentBrowser = AgentBrowserController();
  GatewayHtmlPreviewController? _gatewayHtmlPreview;

  /// Per-chat sandboxed local gateway HTML preview controller (for explicit
  /// `preview.open` host HTML file paths). Distinct from the live web
  /// [agentBrowser] and never requires Agent Browser to be switched on.
  GatewayHtmlPreviewController get gatewayHtmlPreview =>
      _gatewayHtmlPreview ??= GatewayHtmlPreviewController(
        createFilesClient:
            ({required String? sessionId, required int maxDownloadBytes}) =>
                gateway.createFilesClient(
                  sessionId: sessionId,
                  maxDownloadBytes: maxDownloadBytes,
                ),
        captureScope: () => GatewayHtmlPreviewScope(
          connectionId: gateway.connection.id,
          accountEpoch: ConnectionMutationBarrier.capture(
            gateway.connection.id,
          ),
          profile: gateway.profile,
          storedSessionId: storedId,
          runtimeId: runtimeId,
          bindingEpoch: _bindingEpoch,
        ),
        isScopeCurrent: (scope) =>
            !_disposed &&
            draftOwnerCurrent &&
            receiveOwner?.call() != false &&
            gateway.connection.id == scope.connectionId &&
            ConnectionMutationBarrier.isCurrent(
              scope.connectionId,
              scope.accountEpoch,
            ) &&
            gateway.profile == scope.profile &&
            storedId == scope.storedSessionId &&
            runtimeId == scope.runtimeId &&
            _bindingEpoch == scope.bindingEpoch,
      );
  void Function()? _unregisterPreviewHandler;

  /// One-time per-chat consent prompt when Hermes calls `preview.open` while
  /// the Agent Browser setting is switched OFF.
  ({String url, String label})? agentBrowserConsentPrompt;
  bool _agentBrowserConsentDeclined = false;

  /// Small in-chat notice when Hermes calls `preview.open` on Linux (no
  /// embedded WebView engine), offering "Open in system browser".
  ({String url, String label})? agentBrowserUnsupportedNotice;

  /// User tapped "Turn on Agent browser" on the one-time consent card: enables
  /// the device setting and opens the requested URL.
  Future<void> acceptAgentBrowserConsent([SharedPreferences? prefs]) async {
    final pending = agentBrowserConsentPrompt;
    agentBrowserConsentPrompt = null;
    await AgentBrowserPlatform.instance.setEnabled(true, prefs);
    if (_disposed) return;
    if (pending != null) {
      _gatewayHtmlPreview?.close();
      unawaited(agentBrowser.openUrl(pending.url, label: pending.label));
    }
    _changedNow();
  }

  /// User tapped "Not now" on the one-time consent card.
  void declineAgentBrowserConsent() {
    _agentBrowserConsentDeclined = true;
    agentBrowserConsentPrompt = null;
    _changedNow();
  }

  void dismissAgentBrowserUnsupportedNotice() {
    if (agentBrowserUnsupportedNotice == null) return;
    agentBrowserUnsupportedNotice = null;
    _changedNow();
  }

  bool _handlePreviewRequest(
    GatewayServerRequest req, {
    required bool fallbackOnly,
  }) {
    if (_disposed || !draftOwnerCurrent || receiveOwner?.call() == false) {
      return false;
    }
    final sid = req.params['session_id']?.toString();
    final rt = runtimeId;
    if (sid == null || sid.isEmpty || rt == null || sid != rt) return false;

    if (!fallbackOnly) {
      if (agentBrowser.isOpen) {
        unawaited(_executeAgentBrowserRequest(req, expectedRuntimeId: rt));
        return true;
      }
      if (_gatewayHtmlPreview?.isOpen == true) {
        final err = GatewayHtmlPreviewController.unsupportedActionError();
        if (req.respond({'value': jsonEncode(err)})) {
          gateway.forgetPreviewRequest(req.id);
        }
        return true;
      }
      return false;
    }

    final platform = AgentBrowserPlatform.instance;
    if (!platform.isSupportedPlatform) {
      final err = AgentBrowserController.unsupportedError(
        isLinux: platform.isLinux,
      );
      if (req.respond({'value': jsonEncode(err)})) {
        gateway.forgetPreviewRequest(req.id);
      }
      return true;
    }
    if (!AgentBrowserPlatform.enabledNotifier.value) {
      final err = AgentBrowserController.disabledError();
      if (req.respond({'value': jsonEncode(err)})) {
        gateway.forgetPreviewRequest(req.id);
      }
      return true;
    }
    return false;
  }

  Future<void> _executeAgentBrowserRequest(
    GatewayServerRequest req, {
    required String expectedRuntimeId,
  }) async {
    bool isStillValid() =>
        !_disposed &&
        draftOwnerCurrent &&
        runtimeId == expectedRuntimeId &&
        gateway.isPreviewRequestOpen(req);

    if (!isStillValid()) return;
    final result = req.method == 'preview.read'
        ? await agentBrowser.handleRead(req.params, isStillValid: isStillValid)
        : await agentBrowser.handleAct(
            req.params,
            replayed: req.replayed,
            isStillValid: isStillValid,
          );
    if (result == null || !isStillValid()) return;
    if (req.respond({'value': jsonEncode(result)})) {
      gateway.forgetPreviewRequest(req.id);
    }
  }

  /// The computer slept or the session locked with this turn running: the
  /// paused socket cannot see it end, so keep-awake waits until this chat
  /// has re-attached and caught up after the pause ([_reattach]).
  void _onSleepGate() {
    if (_disposed) return;
    if (SystemSleepGate.instance.value && running) {
      SystemSleepGate.instance.holdReconcile(this);
    }
  }

  final NextGenGateway gateway;
  final bool inlineBotChild;

  /// Canonical Bot Chat pages keep their existing model-owned message_agent
  /// workflow; ordinary chat views explicitly orchestrate separate turns.
  final bool dispatchInlineBotMentions;
  final bool Function()? sendOwner;
  final Object? Function()? sendOwnerIdentity;

  /// Observation/control authority outlives a revoked pending-submit lease.
  final bool Function()? receiveOwner;
  late final _inlineBots = _InlineBotTurns(this);
  @override
  bool get hasOwnedRunningWork =>
      !inlineBotChild &&
      _inlineBots.current &&
      _inlineBots.entries.any(
        (e) =>
            e.chat?.running == true ||
            (e.sharedMode &&
                (e.activity == AgentActivity.working ||
                    e.activity == AgentActivity.waiting)) ||
            e.phase == 'creating' ||
            e.phase == 'submitting',
      );
  @override
  bool get hasOwnedOpenRequest =>
      !inlineBotChild &&
      _inlineBots.current &&
      _inlineBots.entries.any((e) => e.chat?.hasOpenRequest == true);
  Future<void> get inlineBotShutdown => _inlineBots.shutdown;
  List<NgInlineBotItem> get inlineBotTurns =>
      List.unmodifiable(_inlineBots.entries);

  /// Stable request-time ordering without changing the main transcript or
  /// feeding another bot's output into the selected model. `[SILENT]`
  /// control replies are projected out here (#540); [items] keeps them.
  List<NgItem> get transcriptItems {
    if (inlineBotChild ||
        viewingHistoryWindow ||
        !_inlineBots.current ||
        _inlineBots.entries.isEmpty) {
      return ngWithoutSilentReplies(items);
    }
    final result = List<NgItem>.of(ngWithoutSilentReplies(items));
    final firstLoadedPrompt = items.whereType<NgUserItem>().firstOrNull;
    for (final entry in _inlineBots.entries) {
      if (entry.sharedMode) {
        final source = result.indexWhere(
          (item) =>
              item is NgUserItem &&
              ((entry.sourceSubmission != null &&
                      item.submissionId == entry.sourceSubmission) ||
                  (entry.sharedJob?.snapshot != null &&
                      item.rowId == entry.sharedJob!.snapshot!.anchorRowId)),
        );
        if (source < 0) continue;
        var after = source + 1;
        while (after < result.length && result[after] is! NgUserItem) {
          after++;
        }
        result.insert(after, entry);
        continue;
      }
      if (hasOlder &&
          firstLoadedPrompt?.time != null &&
          entry.time.isBefore(firstLoadedPrompt!.time!)) {
        continue;
      }
      final index = result.indexWhere((item) {
        final time = switch (item) {
          NgUserItem() => item.time,
          NgAssistantItem() => item.time,
          NgNoticeItem() => item.time,
          NgCommandItem() => item.time,
          NgSystemItem() => item.time,
          NgInlineBotItem() => item.time,
        };
        return time != null && time.isAfter(entry.time);
      });
      result.insert(index < 0 ? result.length : index, entry);
    }
    return result;
  }

  @override
  final String draftKey;

  /// One-shot composer prefill (used by validated `hermes://` deep links).
  /// Consumed exactly once by the chat view on mount; never re-applied.
  String? _initialText;
  String? consumeInitialText() {
    final value = _initialText;
    _initialText = null;
    if (value == null || value.trim().isEmpty) return null;
    return value;
  }

  /// Offers a deep-link prefill to this chat's view (a mounted view picks it
  /// up on its next change notification, a new one when it mounts). The view
  /// appends it after any unsent draft; nothing is sent.
  void offerInitialText(String text) {
    if (_disposed || text.trim().isEmpty) return;
    _initialText = text;
    notifyListeners();
  }

  bool get draftOwnerCurrent => !_disposed && gateway.draftAccountCurrent;
  final Object? _imageEpoch;
  PreparedImageTarget? get imageTarget {
    final stored = storedId;
    if (_disposed ||
        stored == null ||
        !ConnectionMutationBarrier.isCurrent(
          gateway.connection.id,
          _imageEpoch,
        )) {
      return null;
    }
    return PreparedImageTarget(
      gateway.connection,
      stored,
      gateway.sessionAuthority
          ? PreparedImageTransport.nextgenCanonical
          : PreparedImageTransport.nextgenPending,
    );
  }

  String? _workingDirectory;
  String? get workingDirectory => _workingDirectory;
  bool _creatingSession = false;
  bool _createUncertain = false;

  /// A deliberate folder pick is local until the first session is created.
  /// Acquire creation authority before its first await; never change a cwd
  /// while create is in flight or after an ambiguous acknowledgement.
  bool get canPickProject =>
      !_disposed &&
      !_creatingSession &&
      !_createUncertain &&
      runtimeId == null &&
      storedId == null &&
      items.isEmpty &&
      !running;

  bool startIn(String? folder) {
    if (!canPickProject) return false;
    _workingDirectory = folder?.trim().isNotEmpty == true ? folder : null;
    _changed();
    return true;
  }

  /// Prepares and caches composer attachments (shared with classic chat).
  final AttachmentDraftService attachmentService;

  /// The stored session id (`/api/sessions`), null until the first send.
  String? _storedId;
  @override
  String? get storedId => _storedId;
  set storedId(String? value) {
    final changed = _storedId != value;
    if (changed) {
      _bindingEpoch++;
      if (_storedId != null && !inlineBotChild) _inlineBots.dispose();
    }
    _storedId = value;
    if (changed) {
      _gatewayHtmlPreview?.invalidateForScopeChange();
    }
  }

  /// The live session id on the current socket.
  int _bindingEpoch = 0;
  String? _runtimeId;
  String? get runtimeId => _runtimeId;
  set runtimeId(String? value) {
    final changed = _runtimeId != value;
    if (changed) {
      _bindingEpoch++;
    }
    _runtimeId = value;
    if (changed) {
      _gatewayHtmlPreview?.invalidateForScopeChange();
    }
  }

  String title;
  final List<NgItem> items = [];
  final List<NgQueued> queued = [];
  bool localQueuePaused = false;

  /// The local row whose editor is open. Drain skips it and may send later
  /// rows in their original order.
  String? editingLocalKey;
  bool _drainScheduled = false;
  bool _running = false;
  @override
  bool get running => _running;
  set running(bool value) {
    if (_running == value) return;
    _running = value;
    gateway.noteChatActivityChanged();
  }

  @override
  bool get hasOpenRequest => request != null;
  bool loadingHistory = false;

  /// Earlier rows remain on the gateway; [loadOlder] fetches the next page.
  bool hasOlder = false;
  bool loadingOlder = false;

  /// Ids of the stored rows behind the transcript, oldest first; their
  /// count is the baseline offset (from the newest) of the next older page,
  /// raised by [_olderShift] for rows a page re-served. Only ids are kept:
  /// the rows themselves can be megabytes of tool output.
  final List<String?> _rowIds = [];

  /// A live turn's rows are stored by now, but the transcript shows that
  /// turn as the aggregate it streamed into. [_adoptPersistedIds] walks the
  /// newest pages after the turn ends and adopts the ids at the tail, so
  /// paging treats those rows as shown instead of re-inserting them as
  /// older items.
  bool _adopting = false;

  /// Rows a page re-served because a live turn appended rows after the
  /// window was built. A live turn persists rows while the reader is
  /// scrolled back, moving the newest end under [_rowIds.length]; carrying
  /// the overlap forward keeps every next offset behind the oldest row of
  /// the last page, so paging advances a full page per fetch and an
  /// all-known page cannot occur from growth alone. Reset with the window.
  int _olderShift = 0;

  /// Server-backed prompt index from `GET /api/sessions/{id}/timeline`.
  /// Empty on older gateways lacking the route, where [timelinePrompts] falls
  /// back to loaded [NgUserItem]s unchanged.
  final List<SessionTimelineEntry> _serverTimeline = [];
  bool? _serverTimelineSupported;
  bool loadingTimeline = false;
  bool hasMoreTimeline = false;
  int? _timelineNextCursor;
  int? timelineTotal;

  /// True when [items] currently holds a bounded historical window loaded via
  /// `GET /api/sessions/{id}/messages/around` that stops before the live tail.
  bool viewingHistoryWindow = false;
  bool hasNewerHistory = false;
  int _historyWindowOffset = 0;
  int? jumpingToRowId;

  /// Whether this gateway supports `GET /api/sessions/{id}/timeline`.
  /// Null until probed, false once a missing-route status is observed.
  bool? get serverTimelineSupported =>
      gateway.api.timelineSupported ? _serverTimelineSupported : false;

  /// Whether "Show all" full-message fetches are available on this gateway.
  bool get fullMessageSupported =>
      storedId != null && gateway.api.fullMessageSupported;

  static String _timelinePreviewText(String text) {
    final collapsed = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= 120) return collapsed;
    return '${collapsed.substring(0, 119).trimRight()}…';
  }

  /// Unified chronological prompt index combining server timeline metadata
  /// (including compacted or unloaded prompts) with currently loaded prompts.
  /// On gateways without `/timeline`, returns only loaded prompts unchanged.
  List<NgTimelinePrompt> get timelinePrompts {
    final loadedUsers = [
      for (final item in items)
        if (item is NgUserItem &&
            (item.text.trim().isNotEmpty || item.files.isNotEmpty))
          item,
    ];
    if (_serverTimeline.isEmpty) {
      return [
        for (final u in loadedUsers)
          NgTimelinePrompt(
            itemKey: u.key,
            rowId: u.rowId,
            preview: _timelinePreviewText(
              u.text.trim().isNotEmpty ? u.text : u.files.join(', '),
            ),
            timestamp: u.time == null
                ? null
                : u.time!.millisecondsSinceEpoch / 1000,
          ),
      ];
    }
    final loadedByRowId = <int, NgUserItem>{
      for (final u in loadedUsers)
        if (u.rowId != null) u.rowId!: u,
    };
    final seenRowIds = <int>{};
    final merged = <NgTimelinePrompt>[];
    for (final entry in _serverTimeline) {
      seenRowIds.add(entry.rowId);
      final loaded = loadedByRowId[entry.rowId];
      merged.add(
        NgTimelinePrompt(
          itemKey: loaded?.key,
          rowId: entry.rowId,
          preview: entry.preview,
          timestamp: entry.timestamp,
        ),
      );
    }
    // Preserve live prompts sent during this visit before the next refresh.
    if (!viewingHistoryWindow) {
      for (final u in loadedUsers) {
        if (u.rowId != null && seenRowIds.contains(u.rowId)) continue;
        merged.add(
          NgTimelinePrompt(
            itemKey: u.key,
            rowId: u.rowId,
            preview: _timelinePreviewText(
              u.text.trim().isNotEmpty ? u.text : u.files.join(', '),
            ),
            timestamp: u.time == null
                ? null
                : u.time!.millisecondsSinceEpoch / 1000,
          ),
        );
      }
    }
    return merged;
  }

  /// Fetches (or pages forward) the server-backed prompt timeline via
  /// `GET /api/sessions/{id}/timeline`. Silently falls back to the in-memory
  /// timeline on older gateways lacking the route.
  Future<void> loadTimeline({bool more = false}) async {
    final id = storedId;
    if (id == null || _disposed || loadingTimeline) return;
    if (!gateway.api.timelineSupported) {
      _serverTimelineSupported = false;
      return;
    }
    final afterRowId = more ? _timelineNextCursor : 0;
    if (more && (!hasMoreTimeline || afterRowId == null)) return;
    loadingTimeline = true;
    _changed();
    try {
      final page = await gateway.api.getSessionTimeline(
        id,
        limit: ngTimelinePageLimit,
        afterRowId: afterRowId ?? 0,
      );
      if (_disposed || storedId != id) return;
      if (page == null) {
        if (!gateway.api.timelineSupported) {
          _serverTimelineSupported = false;
        }
        return;
      }
      _serverTimelineSupported = true;
      if (!more) {
        _serverTimeline
          ..clear()
          ..addAll(page.entries);
      } else {
        final byId = <int, SessionTimelineEntry>{
          for (final e in _serverTimeline) e.rowId: e,
        };
        for (final e in page.entries) {
          byId[e.rowId] = e;
        }
        _serverTimeline
          ..clear()
          ..addAll(byId.values);
      }
      hasMoreTimeline = page.hasMore;
      _timelineNextCursor = page.nextCursor;
      timelineTotal = page.total;
    } catch (_) {
      // Timeline is supplementary; never disrupt chat on transient failures.
    } finally {
      loadingTimeline = false;
      if (!_disposed) _changed();
    }
  }

  /// Jumps to a prompt from [timelinePrompts]. Returns the loaded [NgItem.key]
  /// when ready to scroll to it, loading a bounded page around [prompt.rowId]
  /// via `GET /api/sessions/{id}/messages/around` if it is not in memory.
  Future<String?> jumpToTimelinePrompt(NgTimelinePrompt prompt) async {
    if (prompt.itemKey != null &&
        items.any((item) => item.key == prompt.itemKey)) {
      return prompt.itemKey;
    }
    final rowId = prompt.rowId;
    if (rowId != null) {
      for (final item in items) {
        if (item is NgUserItem && item.rowId == rowId) {
          return item.key;
        }
      }
    }
    final id = storedId;
    if (id == null ||
        rowId == null ||
        rowId < 1 ||
        _disposed ||
        !gateway.api.messagesAroundSupported) {
      return null;
    }
    jumpingToRowId = rowId;
    _changed();
    try {
      final body = await gateway.api.getMessagesAroundBytes(
        id,
        rowId: rowId,
        limit: ngMessagesAroundLimit,
        toolPreviewChars: ngToolOutputPreviewChars,
      );
      if (body == null || _disposed || storedId != id) return null;
      final page = await ngDecodeMessagesAround(body);
      if (_disposed || storedId != id || page.messages.isEmpty) return null;
      kanban.observeHistoryRows(page.messages);
      final built = _itemsFrom(page.messages);
      if (built.isEmpty) return null;
      hasOlder = page.hasOlder;
      hasNewerHistory = page.hasNewer;
      viewingHistoryWindow = page.hasNewer;
      _historyWindowOffset = page.offset;
      _olderShift = 0;
      _rowIds
        ..clear()
        ..addAll(page.messages.map((r) => r['id']?.toString()));
      items
        ..clear()
        ..addAll(built);
      _changedNow();
      for (final item in items) {
        if (item is NgUserItem && item.rowId == rowId) return item.key;
      }
      final firstPrompt = items.whereType<NgUserItem>().firstOrNull;
      return firstPrompt?.key ?? items.first.key;
    } catch (_) {
      return null;
    } finally {
      if (jumpingToRowId == rowId) jumpingToRowId = null;
      if (!_disposed) _changed();
    }
  }

  /// Leaves a jumped historical window and reloads the live transcript tail.
  Future<void> returnToLatest() async {
    final wasHistorical = viewingHistoryWindow || hasNewerHistory;
    viewingHistoryWindow = false;
    hasNewerHistory = false;
    _historyWindowOffset = 0;
    if (!wasHistorical) return;
    await reloadTranscript();
  }

  /// Fetches the full, untruncated tool output for [tool] via
  /// `GET /api/sessions/{id}/messages/{message_id}` ("Show all").
  Future<bool> fetchFullToolOutput(NgTool tool) async {
    final id = storedId;
    final rowId = tool.rowId;
    if (id == null ||
        rowId == null ||
        rowId < 1 ||
        tool.loadingFull ||
        _disposed ||
        !gateway.api.fullMessageSupported) {
      return false;
    }
    tool.loadingFull = true;
    tool.fullLoadError = null;
    _changed();
    try {
      final res = await gateway.api.getSessionMessage(id, rowId);
      if (_disposed || storedId != id) return false;
      if (res == null) {
        tool.loadingFull = false;
        if (!gateway.api.fullMessageSupported) {
          tool.fullLoadError = null;
        } else {
          tool.fullLoadError = ngL.ng_h1tt_full_message_failed;
        }
        _changed();
        return false;
      }
      final fullText = _plain(
        res.message['display_content'] ?? res.message['content'],
      );
      tool.output = fullText;
      tool.summary = _firstLine(fullText);
      tool.truncated = false;
      tool.fullLoaded = true;
      tool.loadingFull = false;
      tool.fullLoadError = null;
      _changed();
      return true;
    } catch (_) {
      tool.loadingFull = false;
      tool.fullLoadError = ngL.ng_h1tt_full_message_failed;
      if (!_disposed) _changed();
      return false;
    }
  }

  /// Fetches the full, untruncated text for a truncated user prompt.
  Future<bool> fetchFullUserMessage(NgUserItem item) async {
    final id = storedId;
    final rowId = item.rowId;
    if (id == null ||
        rowId == null ||
        rowId < 1 ||
        item.loadingFull ||
        _disposed ||
        !gateway.api.fullMessageSupported) {
      return false;
    }
    item.loadingFull = true;
    item.fullLoadError = null;
    _changed();
    try {
      final res = await gateway.api.getSessionMessage(id, rowId);
      if (_disposed || storedId != id) return false;
      if (res == null) {
        item.loadingFull = false;
        item.fullLoadError = gateway.api.fullMessageSupported
            ? ngL.ng_h1tt_full_message_failed
            : null;
        _changed();
        return false;
      }
      final rawText = _plain(
        res.message['display_content'] ?? res.message['content'],
      );
      final (body, _) = splitFileRefs(rawText);
      item.text = body;
      item.truncated = false;
      item.fullLoaded = true;
      item.loadingFull = false;
      item.fullLoadError = null;
      _changed();
      return true;
    } catch (_) {
      item.loadingFull = false;
      item.fullLoadError = ngL.ng_h1tt_full_message_failed;
      if (!_disposed) _changed();
      return false;
    }
  }

  /// Fetches the full, untruncated text for a truncated assistant reply.
  Future<bool> fetchFullAssistantMessage(NgAssistantItem item) async {
    final id = storedId;
    final rowId = item.truncatedRowId;
    if (id == null ||
        rowId == null ||
        rowId < 1 ||
        item.loadingFull ||
        _disposed ||
        !gateway.api.fullMessageSupported) {
      return false;
    }
    item.loadingFull = true;
    item.fullLoadError = null;
    _changed();
    try {
      final res = await gateway.api.getSessionMessage(id, rowId);
      if (_disposed || storedId != id) return false;
      if (res == null) {
        item.loadingFull = false;
        item.fullLoadError = gateway.api.fullMessageSupported
            ? ngL.ng_h1tt_full_message_failed
            : null;
        _changed();
        return false;
      }
      final fullText = _plain(
        res.message['display_content'] ?? res.message['content'],
      );
      final segment = item._truncatedSegment;
      if (segment != null &&
          segment.isNotEmpty &&
          item.text.contains(segment)) {
        item.text = item.text.replaceFirst(segment, fullText);
      } else {
        item.text = fullText;
      }
      item._truncatedSegment = null;
      item.truncated = false;
      item.fullLoaded = true;
      item.loadingFull = false;
      item.fullLoadError = null;
      _changed();
      return true;
    } catch (_) {
      item.loadingFull = false;
      item.fullLoadError = ngL.ng_h1tt_full_message_failed;
      if (!_disposed) _changed();
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchRows(
    String id, {
    required int limit,
    int offset = 0,
  }) async => ngDecodeHistory(
    await gateway.api.getMessagesBytes(
      id,
      limit: limit,
      offset: offset,
      latest: true,
    ),
  );
  String? historyError;
  String? status;
  String? thinkingFrame;
  String? error;
  FailureSurface? turnFailure;
  NgInputRequest? request;

  /// The open `manage_catalog` install card of this chat, if any.
  CatalogOperation? catalog;

  /// Answers this chat's catalog card through `connection.respond`, owned
  /// by this chat's runtime session. False when the card is not this chat's
  /// open operation any more or the gateway refused the answer.
  Future<bool> respondCatalog(
    CatalogOperation operation,
    Map<String, dynamic> answer,
  ) async {
    final current = catalog;
    final runtime = runtimeId;
    if (_disposed ||
        runtime == null ||
        current == null ||
        current.opId != operation.opId ||
        current.settled) {
      return false;
    }
    final result = await gateway.call('connection.respond', {
      'owner': {'type': 'session', 'session_id': runtime},
      'op_id': operation.opId,
      'result': answer,
    });
    return result['status'] == 'ok';
  }

  /// Hides a settled catalog card.
  void dismissCatalog(String opId) {
    if (catalog?.opId != opId || !(catalog?.settled ?? false)) return;
    catalog = null;
    _changed();
  }

  String? model;
  String? provider;
  String? reasoningEffort;

  /// What the route actually sends. Empty until session.info stamps it.
  String? reasoningEffortWire;
  NgUsage? usage;
  DateTime? promptCacheWarmUntil;
  DateTime? turnStartedAt;

  /// The agent's plan, shown above the composer (Kyllene's task list).
  NgTodoList? todos;

  /// [todos] was written by the turn running now, not kept from an earlier
  /// one; a past plan shows folded as "Last plan".
  bool todosLive = false;

  /// The session's goal, loop and heartbeat (Kyllene's control strip).
  NgSessionControl? control;

  /// The control action in flight, and the last one's failure.
  NgControlAction? controlBusy;
  String? controlError;

  /// Delegated child agents this chat has seen (Kyllene's subagent dock).
  final List<NgSubagent> subagents = [];
  final Map<String, Map<String, int>> _delegationCompletions = {};

  /// When the current batch of subagents started: the dock lists those
  /// since, so one delegation's finished siblings stay beside its live ones.
  DateTime? subagentBatchStart;

  /// The Kanban cards this chat sent to the board, for the dock: its own
  /// `kanban_create` / `kanban_link` calls plus the cards the board says this
  /// session created. Reads through this chat's own gateway owner only.
  late final ChatKanbanDockController kanban = ChatKanbanDockController(
    connectionId: gateway.connection.id,
    profile: gateway.profile,
    openSource: () => _disposed
        ? null
        : debugKanbanSource?.call() ?? WorkspaceChatKanbanSource(kanbanOwner),
    // The dock reads over the socket this chat opened; it never opens one.
    // The socket itself is asked, as [NextGenGateway.connected] asks it: a
    // connected state alone does not mean a socket is there to reuse.
    online: () =>
        debugKanbanSource != null || (gateway.socket?.isConnected ?? false),
  )..setChat(primaryId: storedId);

  /// The gateway owner the dock reads the board and opens it through.
  RemoteWorkspaceOwner get kanbanOwner => debugKanbanOwner ?? gateway.workspace;

  @visibleForTesting
  RemoteWorkspaceOwner? debugKanbanOwner;

  @visibleForTesting
  ChatKanbanSource Function()? debugKanbanSource;

  /// Keep transcript-only completions visible until the next batch, so their
  /// unverified status does not silently disappear with the last live child.
  List<NgSubagent> get dockSubagents {
    final start = subagentBatchStart;
    if (start == null) return const [];
    final batch = [
      for (final a in subagents)
        if (a.status.live || !a.startedAt.isBefore(start)) a,
    ];
    return batch.any((a) => a.status.live || a.completionUnverified)
        ? batch
        : const [];
  }

  bool _controlUnsupported = false;

  /// True once the session owner has reported `queue_held` in a snapshot or
  /// `session.info` fanout (`canonical_sessions.py:170-172`). Pre-1.0 owners
  /// omit it and must never be sent `hold_queue` on `session.interrupt`.
  bool ownerSupportsQueueHold = false;

  /// True while the session owner is holding its server-side FIFO queue after
  /// a person's Stop (`session.interrupt hold_queue`).
  bool serverQueueHeld = false;

  /// Count of server-queued rows reported by the latest snapshot/fanout.
  int serverQueuedCount = 0;

  /// The unknown admissions recovered after an owner restart, each fenced by
  /// the generation stamped on THAT row (not the chat's newer live generation).
  final Map<String, int> _unknownAdmissions = {};

  bool resumingHeldQueue = false;

  /// True once a gateway answered `session.undo` (or canonical rewind) with
  /// `-32601`; hides the Undo control cleanly with no error noise.
  bool undoUnsupported = false;

  bool undoing = false;

  /// Whether an explicit Undo last turn control should be offered right now.
  bool get canUndo =>
      !gateway.isDisposed &&
      !running &&
      !undoing &&
      !undoUnsupported &&
      (storedId != null || runtimeId != null) &&
      items.any((item) => item is NgUserItem);

  /// Retained canonical rewind mutation for `/undo` so a retry after a lost
  /// reply re-presents the original `request_id` and `target_message_id`
  /// rather than deriving a second turn to undo (`canonical-protocol.ts:328`).
  Map<String, dynamic>? _retainedUndoMutation;

  void Function(String storedId)? onCreated;
  void Function()? onTurnFinished;

  final List<StreamSubscription<dynamic>> _subs = [];
  int _seq = 0;
  bool _disposed = false;
  bool get isDisposed => _disposed;
  bool _attaching = false;
  Completer<void>? _attachCompleter;
  int? _revision;
  int? _executionGeneration;

  String _key(String prefix) => '$prefix-${_seq++}';

  /// Coalesces high-frequency streaming deltas to one notification per frame.
  /// Terminal events (turn end, errors, requests) use [_changedNow] instead.
  bool _framePending = false;
  bool _pendingNonDelta = false;
  String? _pendingStreamDeltaKey;
  String? _notifyingStreamDeltaKey;

  /// Non-null only during a [notifyListeners] callback when every change
  /// coalesced into this frame was a pure append onto an already-open
  /// [NgAssistantItem] with this key: to its already-non-empty text, or to
  /// its already-non-empty reasoning.
  String? get streamingDeltaOnlyItemKey => _notifyingStreamDeltaKey;

  void _scheduleFrameNotify() {
    if (_disposed || _framePending) return;
    _framePending = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _framePending = false;
      final deltaKey = _pendingNonDelta ? null : _pendingStreamDeltaKey;
      _pendingNonDelta = false;
      _pendingStreamDeltaKey = null;
      if (_disposed) return;
      _notifyingStreamDeltaKey = deltaKey;
      try {
        notifyListeners();
      } finally {
        _notifyingStreamDeltaKey = null;
      }
    });
  }

  void _changed() {
    if (_disposed) return;
    _pendingNonDelta = true;
    _pendingStreamDeltaKey = null;
    _scheduleFrameNotify();
  }

  void _changedStreamDelta(String itemKey) {
    if (_disposed) return;
    if (!_pendingNonDelta) {
      if (_pendingStreamDeltaKey == null || _pendingStreamDeltaKey == itemKey) {
        _pendingStreamDeltaKey = itemKey;
      } else {
        _pendingNonDelta = true;
        _pendingStreamDeltaKey = null;
      }
    }
    _scheduleFrameNotify();
  }

  /// Immediate notification for terminal/lifecycle events.
  void _changedNow() {
    if (_disposed) return;
    _framePending = false;
    _pendingNonDelta = false;
    _pendingStreamDeltaKey = null;
    _notifyingStreamDeltaKey = null;
    notifyListeners();
  }

  bool get isNew => storedId == null;

  /// Loads the transcript, then attaches to the live session.
  Future<void> open() async {
    final id = storedId;
    if (id == null) {
      unawaited(_ensureInfo());
      return;
    }
    loadingHistory = true;
    historyError = null;
    _changed();
    try {
      final messages = await _fetchRows(id, limit: ngHistoryPage);
      if (_disposed) return;
      _setRows(messages, ngHistoryPage);
      // A page of hidden or tool-only rows shows nothing: reach back a few
      // pages for something to show rather than an empty chat.
      for (var i = 0; i < 4 && items.isEmpty && hasOlder && !_disposed; i++) {
        loadingHistory = false;
        await loadOlder();
        loadingHistory = true;
      }
    } catch (e) {
      historyError = ngL.ng_couldn_t_load_this_chat(e);
    } finally {
      loadingHistory = false;
      _changed();
    }
    unawaited(loadTimeline());
    await _attach();
    if (!inlineBotChild && !_disposed) await _inlineBots.restore();
  }

  Future<void> _ensureInfo() async {
    try {
      final info = await gateway.dashboard.getModelInfo();
      model ??= info['model']?.toString();
      provider ??= info['provider']?.toString();
      _changed();
    } catch (_) {
      // The model chip shows "Default" until a session reports one.
    }
  }

  Future<void> _attach() async {
    final id = storedId;
    if (id == null || _disposed) return;
    if (_attaching) {
      await _attachCompleter?.future;
      return;
    }
    _attaching = true;
    final attaching = Completer<void>();
    _attachCompleter = attaching;
    try {
      await gateway.connected();
      final known = gateway.openRequestIdsFor([id, runtimeId]);
      final result = await gateway.call('session.resume', {
        'session_id': id,
        'source': 'desktop',
        'omit_messages': true,
        'defer_history': true,
        // The canonical resume model forbids inline_images (#291).
        if (!gateway.sessionAuthority) 'inline_images': false,
      });
      if (_disposed || storedId != id) return;
      _withAuthority(result);
      // The first canonical attach starts the cursor at the snapshot's
      // watermark. A later one (a poll, a re-attach after a replay) keeps the
      // cursor of what was actually applied, so the bridged frames count.
      if (gateway.sessionAuthority && _cursor == null) {
        _acceptSnapshot(result);
      }
      runtimeId = result['session_id']?.toString() ?? runtimeId;
      if (runtimeId != null) gateway.bindRuntime(runtimeId!, id);
      // A compressed chat resumes as its continuation: cards it creates
      // from here on carry that session id.
      kanban.setChat(
        primaryId: id,
        aliases: [
          for (final key in const ['stored_session_id', 'resumed'])
            if (result[key] case final String alias) alias,
        ],
      );
      for (final key in const ['stored_session_id', 'resumed']) {
        if (result[key] case final String alias) _adoptContinuationId(alias);
      }
      final wasRunning = running;
      running = result['running'] == true;
      _restoreTurnClock(result);
      if (running && !wasRunning) {
        _captureGitTurnBaseline();
      }
      _withInfo(result['info']);
      _withTodos(NgTodoList.parse(result['todo_state']));
      _attachedOnce = true;
      unawaited(refreshControl());
      unawaited(refreshSubagents());
      // The server's list is authoritative: one answered elsewhere is gone.
      gateway.reconcileOpenRequests(result['open_requests'], known: known);
      // Requests that arrived before this chat bound its runtime id.
      for (final pending in gateway.openRequests.values) {
        _onServerRequest(pending);
      }
      _changed();
    } catch (e) {
      if (!_disposed) {
        error = ngL.ng_live_updates_are_unavailable(_clean(e));
        _changed();
      }
    } finally {
      _attaching = false;
      if (!attaching.isCompleted) attaching.complete();
      _attachCompleter = null;
    }
  }

  static int? _authorityInt(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  void _withAuthority(Map<String, dynamic> raw) {
    final previousGeneration = _executionGeneration;
    final incomingGeneration = _authorityInt(raw['execution_generation']);
    _adoptRevision(raw['revision']);
    _adoptExecutionGeneration(raw['execution_generation']);
    _adoptQueueState(
      raw,
      unknownAuthoritative:
          incomingGeneration == null ||
          previousGeneration == null ||
          incomingGeneration >= previousGeneration,
    );
  }

  /// Mirrors `queue_held`, server-queued row count and lost admissions from
  /// canonical `session.resume`/`session.create` snapshots and `session.info`
  /// fanouts (`gateway/session_authority.py:577`,
  /// `gateway/session_controls.py:830`). A delayed older fanout must not erase
  /// a newer snapshot's still-actionable Discard rows.
  void _adoptQueueState(Object? raw, {bool unknownAuthoritative = true}) {
    if (raw is! Map) return;
    final info = raw['info'];
    final heldRaw = raw.containsKey('queue_held')
        ? raw['queue_held']
        : info is Map && info.containsKey('queue_held')
        ? info['queue_held']
        : null;
    if (heldRaw is bool) {
      ownerSupportsQueueHold = true;
      serverQueueHeld = heldRaw;
    }
    final pending =
        raw['pending'] ??
        raw['pending_submissions'] ??
        (info is Map ? info['pending_submissions'] : null);
    if (pending is List) {
      var queuedRows = 0;
      final unknown = <String, int>{};
      for (final row in pending) {
        if (row is! Map) continue;
        if (row['status'] == 'queued') queuedRows++;
        if (row['status'] != 'unknown') continue;
        final id = row['admission_id']?.toString().trim() ?? '';
        final generation = _authorityInt(row['execution_generation']);
        if (id.isNotEmpty && generation != null && generation > 0) {
          unknown[id] = generation;
        }
      }
      serverQueuedCount = queuedRows;
      if (unknownAuthoritative) {
        _unknownAdmissions
          ..clear()
          ..addAll(unknown);
      }
      if (queuedRows == 0 && heldRaw == null) {
        serverQueueHeld = false;
      }
    }
  }

  void _adoptRevision(Object? value, {bool authoritative = false}) {
    final next = _authorityInt(value);
    if (next == null) return;
    if (authoritative || _revision == null || next > _revision!) {
      _revision = next;
    }
    final retained = _retainedModelMutation;
    final expected = _authorityInt(retained?['expected_revision']);
    if (retained != null && expected != null && expected < next) {
      final payload = retained['payload'];
      final sentToken = payload is Map ? payload['confirm']?.toString() : null;
      _clearRetainedModelMutation();
      if (sentToken != null && sentToken == _modelConfirmationToken) {
        _clearModelConfirmation();
      }
    }
    final retainedUndo = _retainedUndoMutation;
    final undoExpected = _authorityInt(retainedUndo?['expected_revision']);
    if (retainedUndo != null && undoExpected != null && undoExpected < next) {
      _retainedUndoMutation = null;
    }
  }

  void _adoptExecutionGeneration(Object? value) {
    final next = _authorityInt(value);
    if (next == null) return;
    if (_executionGeneration == null || next > _executionGeneration!) {
      _executionGeneration = next;
    }
  }

  static String _clean(Object e) => switch (e) {
    NgBridgeException() => ngBridgeErrorMessage(e),
    AgentMentionResolutionException() => ngL.check_the_connection_and_try_again,
    // The transport's own refusals, in the user's language.
    JsonRpcError(reason: rewindTargetUnsavedReason) =>
      ngL.rewind_target_unsaved,
    JsonRpcError(reason: rewindFencesUnknownReason) =>
      ngL.rewind_session_changed,
    _ => _cleanText(e),
  };

  static String _cleanText(Object e) => e
      .toString()
      .replaceFirst('Bad state: ', '')
      .replaceFirst('Exception: ', '')
      .replaceFirst(_jsonRpcPrefixRe, '');

  void _captureGitTurnBaseline() {
    final session = storedId;
    if (session == null || session.isEmpty) return;
    unawaited(
      captureGitTurnBaseline(owner: gateway.workspace, sessionId: session),
    );
  }

  void _withInfo(Object? raw) {
    if (raw is! Map) return;
    if (running && raw['running'] == true) _restoreTurnClock(raw);
    final m = raw['model']?.toString();
    if (m != null && m.isNotEmpty) model = m;
    final p = raw['provider']?.toString();
    if (p != null && p.isNotEmpty) provider = p;
    if (raw.containsKey('reasoning_effort')) {
      final r = raw['reasoning_effort']?.toString() ?? '';
      reasoningEffort = r.isEmpty ? null : r;
      if (!raw.containsKey('reasoning_effort_wire')) {
        reasoningEffortWire = '';
      }
    }
    if (raw.containsKey('reasoning_effort_wire')) {
      reasoningEffortWire = raw['reasoning_effort_wire']?.toString() ?? '';
    }
    final t = raw['title']?.toString();
    if (t != null && t.trim().isNotEmpty) title = t;
    usage = NgUsage.parse(raw['usage']) ?? usage;
    promptCacheWarmUntil = NgUsage.cacheDeadline(raw, promptCacheWarmUntil);
    // Context compression moves the chat to a continuation session and the
    // gateway says so here (`stored_session_id`). Cards made from then on
    // carry the new id, cards made before keep the old one: the dock counts
    // both as this chat's.
    final stored = raw['stored_session_id'];
    if (stored is String && stored.trim().isNotEmpty) {
      kanban.setChat(primaryId: storedId, aliases: [stored]);
      _adoptContinuationId(stored);
    }
    _adoptQueueState(raw);
  }

  // ── History ─────────────────────────────────────────────────────────

  static String _plain(Object? content) {
    if (content == null) return '';
    if (content is String) return content;
    if (content is List) {
      return content
          .map((part) {
            if (part is String) return part;
            if (part is Map) {
              final type = part['type']?.toString() ?? '';
              if (type.contains('image')) return ngL.task_image_placeholder;
              // Only plain text: a structured `text` value (Kyllene #419)
              // is skipped rather than shown as a Dart map.
              final text = part['text'];
              return text is String ? text : '';
            }
            return '';
          })
          .where((t) => t.isNotEmpty)
          .join('\n');
    }
    if (content is Map) {
      final text = content['text'];
      return text is String ? text : '';
    }
    return '';
  }

  static DateTime? _time(Object? ts) {
    if (ts is num && ts > 0 && ts <= 8640000000000) {
      return DateTime.fromMillisecondsSinceEpoch((ts * 1000).round());
    }
    return null;
  }

  /// A resumed turn may have started before this screen was opened.
  void _restoreTurnClock(Map<Object?, Object?> snapshot) {
    turnStartedAt = running
        ? _time(snapshot['turn_started_at']) ?? turnStartedAt ?? DateTime.now()
        : null;
  }

  /// A runtime notice: a centred line when short, else a collapsed card.
  void _addNotice(String text, {DateTime? time, List<NgItem>? into}) {
    final items = into ?? this.items;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final at = time ?? DateTime.now();
    final report = ngSystemItemFor(_key('s'), {
      'role': 'user',
      'content': trimmed,
    });
    if (report != null) {
      items.add(report..time = at);
    } else if (ngNoticeIsLong(trimmed)) {
      items.add(
        NgSystemItem(_key('s'), kind: NgSystemKind.note, body: trimmed)
          ..time = at,
      );
    } else {
      items.add(NgNoticeItem(_key('n'), trimmed, time: at));
    }
  }

  /// A local command result (side question, background, handoff, compress).
  void showCommandNotice(String text) {
    _addNotice(text);
    _changedNow();
  }

  /// Re-read the transcript after a compression. Does not open a new session.
  Future<void> reloadTranscript() async {
    final id = storedId;
    if (id == null || _disposed) return;
    final messages = await _fetchRows(id, limit: ngHistoryPage);
    if (_disposed) return;
    _setRows(messages, ngHistoryPage);
    _changedNow();
    unawaited(loadTimeline());
  }

  @visibleForTesting
  void debugApplyHistory(
    List<Map<String, dynamic>> messages, {
    int? pageLimit,
  }) => _setRows(messages, pageLimit ?? messages.length + 1);

  /// Shows [page] (the newest rows, asked for with [limit]) as the whole
  /// transcript.
  void _setRows(List<Map<String, dynamic>> page, int limit) {
    kanban.observeHistoryRows(page);
    final full = page.length >= limit;
    final rows = full ? ngFromFirstTurn(page) : page;
    hasOlder = full;
    viewingHistoryWindow = false;
    hasNewerHistory = false;
    _historyWindowOffset = 0;
    _olderShift = 0;
    _rowIds
      ..clear()
      ..addAll(rows.map((r) => r['id']?.toString()));
    items
      ..clear()
      ..addAll(_itemsFrom(rows));
  }

  int? _previousTimelineRowId(int anchorRowId) {
    final idx = _serverTimeline.indexWhere((e) => e.rowId == anchorRowId);
    if (idx > 0) return _serverTimeline[idx - 1].rowId;
    if (idx == 0) return null;
    int? best;
    for (final entry in _serverTimeline) {
      if (entry.rowId < anchorRowId) best = entry.rowId;
    }
    return best;
  }

  Future<void> _loadOlderFromHistoryWindow(String id) async {
    final anchor = items
        .whereType<NgUserItem>()
        .map((u) => u.rowId)
        .whereType<int>()
        .firstOrNull;
    if (anchor == null) {
      hasOlder = false;
      return;
    }
    final prevRowId = _previousTimelineRowId(anchor);
    if (prevRowId == null) {
      if (!hasMoreTimeline) hasOlder = false;
      return;
    }
    final body = await gateway.api.getMessagesAroundBytes(
      id,
      rowId: prevRowId,
      limit: ngMessagesAroundLimit,
      toolPreviewChars: ngToolOutputPreviewChars,
    );
    if (body == null || _disposed || storedId != id || !viewingHistoryWindow) {
      return;
    }
    final prevPage = await ngDecodeMessagesAround(body);
    if (_disposed || storedId != id || !viewingHistoryWindow) return;
    kanban.observeHistoryRows(prevPage.messages);
    final prevEnd =
        prevPage.offset + max(prevPage.messages.length, prevPage.returned);
    if (prevEnd >= _historyWindowOffset) {
      final known = _rowIds.whereType<String>().toSet();
      final unknown = prevPage.messages
          .where((r) => r['id'] == null || !known.contains('${r['id']}'))
          .toList();
      _historyWindowOffset = prevPage.offset;
      hasOlder = prevPage.hasOlder;
      if (unknown.isNotEmpty) {
        _rowIds.insertAll(0, unknown.map((r) => r['id']?.toString()));
        items.insertAll(0, _itemsFrom(unknown));
      }
    } else {
      // A turn longer than the page limit sits between the two pages; show
      // the older bounded page cleanly instead of splicing across a gap.
      _historyWindowOffset = prevPage.offset;
      hasOlder = prevPage.hasOlder;
      hasNewerHistory = true;
      _rowIds
        ..clear()
        ..addAll(prevPage.messages.map((r) => r['id']?.toString()));
      items
        ..clear()
        ..addAll(_itemsFrom(prevPage.messages));
    }
  }

  /// Loads the page of rows before the oldest one shown, as Kyllene does
  /// when the transcript is scrolled near its top.
  Future<void> loadOlder() async {
    final id = storedId;
    if (id == null || !hasOlder || loadingOlder || loadingHistory) return;
    loadingOlder = true;
    _changed();
    try {
      if (viewingHistoryWindow) {
        await _loadOlderFromHistoryWindow(id);
        return;
      }
      final offset = _rowIds.length + _olderShift;
      final guardLength = _rowIds.length;
      final guardShift = _olderShift;
      final page = await _fetchRows(id, limit: ngHistoryPage, offset: offset);
      if (_disposed) return;
      kanban.observeHistoryRows(page);
      // Adoption or a window rebuild during the fetch moved the accounting
      // this page's offset was computed from. Applying it would double-count
      // the adopted rows in the shift; drop it and let the next scroll retry
      // against the current window.
      if (_rowIds.length != guardLength || _olderShift != guardShift) return;
      final full = page.length >= ngHistoryPage;
      final known = _rowIds.whereType<String>().toSet();
      // Rows already shown come again when the chat grew since.
      // Drop rows already shown before trimming: a partially-known page's
      // unseen rows can be the tail of a long turn with no prompt in them,
      // and trimming first would cut exactly those and let the shift
      // advance a whole page past them.
      final unknown = page
          .where((r) => r['id'] == null || !known.contains('${r['id']}'))
          .toList();
      final fresh = full ? ngFromFirstTurn(unknown) : unknown;
      hasOlder = full;
      // Carry the overlap forward: the re-served rows are ones a live turn
      // appended after the window was built, so the next offset must skip
      // them on top of the shown rows instead of pointing back into them.
      // Rows trimmed away below count as neither known nor shown, so the
      // next page re-reads exactly them.
      _olderShift += page.length - unknown.length;
      if (fresh.isNotEmpty) {
        _rowIds.insertAll(0, fresh.map((r) => r['id']?.toString()));
        items.insertAll(0, _itemsFrom(fresh));
      }
    } catch (_) {
      // Scrolling to the top again retries.
    } finally {
      loadingOlder = false;
      _changed();
    }
  }

  /// Adopts the stored ids a finished live turn appended at the newest end.
  /// The transcript already shows the turn as the aggregate it streamed
  /// into, but [_rowIds] never learned those rows, so without this a page
  /// reaching them would re-insert them as older duplicates. Walks newest
  /// pages while the tail is unknown, adopting only the unknown run after
  /// the last known row — unknown rows below it are older history, not yet
  /// shown. The walk has no page cap: it stops at the first known row or a
  /// short page, so a turn of any length is fully adopted. Adopted rows were
  /// being carried by [_olderShift] as unlearned growth, so the shift shrinks
  /// by the adopted count to keep the next offset on real coverage. Best
  /// effort: a window rebuild mid-fetch aborts, and rows that persist between
  /// a fetch and its adopt stay covered by [_olderShift].
  Future<void> _adoptPersistedIds() async {
    final id = storedId;
    if (id == null || _disposed || _adopting) return;
    // An empty trimmed window shows nothing to reconcile against; adopting
    // would mark unseen history as shown. A resync rebuilds the window.
    if (_rowIds.isEmpty) return;
    _adopting = true;
    try {
      var baseline = _rowIds.length;
      for (var page = 0; ; page++) {
        final rows = await _fetchRows(
          id,
          limit: ngHistoryPage,
          offset: page * ngHistoryPage,
        );
        if (_disposed || storedId != id || _rowIds.length != baseline) return;
        // The finished turn's stored rows: its Kanban calls are here even
        // when the gateway sent no live tool events for them.
        kanban.observeHistoryRows(rows);
        final known = _rowIds.whereType<String>().toSet();
        var cut = rows.length;
        while (cut > 0) {
          final rid = rows[cut - 1]['id']?.toString();
          if (rid != null && known.contains(rid)) break;
          cut--;
        }
        if (cut == rows.length) return;
        final adopted = rows.length - cut;
        _rowIds.addAll([
          for (final r in rows.sublist(cut)) r['id']?.toString(),
        ]);
        // The shift was carrying these same rows as unlearned growth; now
        // that they are shown ids, drop them from the shift so the next
        // offset does not overshoot real coverage.
        _olderShift -= adopted;
        if (_olderShift < 0) _olderShift = 0;
        baseline = _rowIds.length;
        if (cut > 0 || rows.length < ngHistoryPage) return;
      }
    } catch (_) {
      // The next turn end or resync tries again; the shift covers the gap.
    } finally {
      _adopting = false;
    }
  }

  List<NgItem> _itemsFrom(List<Map<String, dynamic>> messages) {
    _observeDelegationRows(messages);
    final items = <NgItem>[];
    NgAssistantItem? reply;
    final toolsById = <String, NgTool>{};
    for (final m in messages) {
      final role = m['role']?.toString();
      final displayKind = m['display_kind']?.toString();
      final text = _plain(m['display_content'] ?? m['content']);
      final metadata = m['display_metadata'];
      if (displayKind == 'hidden' ||
          (metadata is Map && metadata['model_only'] == true)) {
        continue;
      }
      // Background results, delegated-task batches, model switches and
      // other runtime notices arrive as rows; show them collapsed.
      final system = ngSystemItemFor(_key('s'), m);
      if (system != null) {
        _observeDelegationCompletion(m);
        // A user-role row ends the reply before it, so the card sits where
        // it happened and the next answer starts a new block.
        reply?.open = false;
        reply = null;
        items.add(system..time = _time(m['timestamp']));
        continue;
      }
      // Merged rows: a summary envelope absorbed into an assistant turn.
      // Collapse the envelope; keep the tail as a visible assistant reply.
      if (role == 'assistant' || role == 'agent' || role == 'user') {
        final split = LegacyLcmSummary.splitEnvelope(text);
        if (split != null) {
          reply?.open = false;
          reply = null;
          items.add(
            NgSystemItem(_key('s'), kind: NgSystemKind.summary, body: split.$1)
              ..time = _time(m['timestamp']),
          );
          // The tail is the assistant's real answer; render it normally.
          if (role == 'user') {
            final (body, files) = splitFileRefs(split.$2);
            items.add(
              NgUserItem(
                _key('u'),
                body,
                time: _time(m['timestamp']),
                files: files,
                fileReferenceText: split.$2,
              ),
            );
          } else {
            reply = NgAssistantItem(_key('a'), open: false);
            reply.text = split.$2;
            items.add(reply);
          }
          continue;
        }
      }
      if (role == 'user') {
        if (displayKind != null &&
            displayKind.isNotEmpty &&
            displayKind != 'steer') {
          reply?.open = false;
          reply = null;
          _addNotice(text, time: _time(m['timestamp']), into: items);
          continue;
        }
        if (text.startsWith('[System:')) continue;
        reply?.open = false;
        reply = null;
        final publicText = publicAgentMentionText(text);
        final (body, files) = splitFileRefs(publicText);
        final rawId = m['id'] ?? m['row_id'];
        final rowId = rawId is int && rawId > 0 ? rawId : null;
        final isTruncated =
            rowId != null &&
            (m['content_truncated'] == true ||
                m['truncated'] == true ||
                m['ng_content_truncated'] == true);
        final rawBytes = m['content_bytes'];
        final rawChars = m['content_chars'];
        items.add(
          NgUserItem(
            _key('u'),
            body,
            rowId: rowId,
            submissionId: metadata is Map && metadata['submission_id'] is String
                ? metadata['submission_id'] as String
                : null,
            time: _time(m['timestamp']),
            steered: displayKind == 'steer',
            files: files,
            fileReferenceText: publicText,
            truncated: isTruncated,
            contentBytes: rawBytes is num ? rawBytes.toInt() : null,
            contentChars: rawChars is num ? rawChars.toInt() : null,
          ),
        );
      } else if (role == 'assistant') {
        reply ??= () {
          final r = NgAssistantItem(_key('a'), open: false);
          items.add(r);
          return r;
        }();
        final reasoning =
            (m['display_reasoning'] ?? m['reasoning'])?.toString() ?? '';
        if (reasoning.trim().isNotEmpty) {
          reply.reasoning = reply.reasoning.isEmpty
              ? reasoning
              : '${reply.reasoning}\n\n$reasoning';
        }
        if (text.trim().isNotEmpty) {
          reply.text = reply.text.isEmpty ? text : '${reply.text}\n\n$text';
          final rawId = m['id'] ?? m['row_id'];
          final rowId = rawId is int && rawId > 0 ? rawId : null;
          if (rowId != null &&
              (m['content_truncated'] == true ||
                  m['truncated'] == true ||
                  m['ng_content_truncated'] == true)) {
            final rawBytes = m['content_bytes'];
            final rawChars = m['content_chars'];
            reply.truncatedRowId = rowId;
            reply._truncatedSegment = text;
            reply.truncated = true;
            reply.contentBytes = rawBytes is num ? rawBytes.toInt() : null;
            reply.contentChars = rawChars is num ? rawChars.toInt() : null;
          }
        }
        reply.time = _time(m['timestamp']) ?? reply.time;
        final calls = m['tool_calls'];
        if (calls is List) {
          for (final call in calls) {
            if (call is! Map) continue;
            final fn = call['function'];
            final id = call['id']?.toString() ?? _key('t');
            final name =
                (fn is Map ? fn['name'] : call['name'])?.toString() ?? 'tool';
            final args = fn is Map ? fn['arguments'] : call['arguments'];
            final tool = NgTool(
              id: id,
              name: name,
              detail:
                  call['label']?.toString() ??
                  (call.containsKey('ng_args_preview')
                      ? call['ng_args_preview']?.toString()
                      : ngArgsPreview(args)),
              input: ngCapStored(
                args is String
                    ? args
                    : (args == null ? null : jsonEncode(args)),
              ),
              startedAt: _time(m['timestamp']),
            );
            toolsById[id] = tool;
            reply.addTool(tool);
          }
        }
      } else if (role == 'tool') {
        final id = m['tool_call_id']?.toString();
        final tool = id == null ? null : toolsById[id];
        if (tool != null) {
          final rawId = m['id'] ?? m['row_id'];
          final rowId = rawId is int && rawId > 0 ? rawId : null;
          final isTruncated =
              rowId != null &&
              (m['content_truncated'] == true ||
                  m['truncated'] == true ||
                  m['ng_content_truncated'] == true ||
                  text.length > ngStoredToolChars);
          final rawBytes = m['content_bytes'];
          final rawChars = m['content_chars'];
          tool.rowId = rowId;
          tool.output = ngCapStored(text);
          tool.summary = _firstLine(text);
          tool.finishedAt = _time(m['timestamp']);
          tool.truncated = isTruncated;
          tool.contentBytes = rawBytes is num ? rawBytes.toInt() : null;
          tool.contentChars = rawChars is num ? rawChars.toInt() : null;
        }
      }
    }
    return items;
  }

  void _observeDelegationRows(List<Map<String, dynamic>> rows) {
    final wasLive = subagents.any((agent) => agent.status.live);
    final visible = [
      for (final row in rows)
        if (row['display_kind'] != 'hidden' &&
            !(row['display_metadata'] is Map &&
                (row['display_metadata'] as Map)['model_only'] == true))
          if (row.containsKey('display_content'))
            {...row, 'content': row['display_content']}
          else
            row,
    ];
    final tasks = recoverDelegatedTasks(visible);
    for (final task in tasks) {
      if (task.delegationId == null) continue;
      ngApplySubagentEvent(
        subagents,
        task.isComplete ? 'subagent.complete' : 'subagent.start',
        {
          'subagent_id': task.id,
          'delegation_id': task.delegationId,
          'goal': task.goal,
          'status': task.status,
          'model': task.model,
          'task_count':
              task.taskCount ??
              tasks
                  .where((other) => other.delegationId == task.delegationId)
                  .map((other) => other.id)
                  .toSet()
                  .length,
        },
      );
    }
    if (!wasLive && subagents.any((agent) => agent.status.live)) {
      subagentBatchStart = subagents
          .where((agent) => agent.status.live)
          .map((agent) => agent.startedAt)
          .reduce((a, b) => a.isBefore(b) ? a : b);
    }
    ngApplyDelegationCompletions(subagents, _delegationCompletions);
    _trimSubagents();
  }

  void _observeDelegationCompletion(Map<String, dynamic> row) {
    final completion = ngDelegationCompletion(row);
    if (completion == null) return;
    final reports = _delegationCompletions.putIfAbsent(
      completion.delegationId,
      () => {},
    );
    reports[completion.identity] = completion.taskCount;
    if (reports.length > 100) reports.remove(reports.keys.first);
    if (_delegationCompletions.length > 100) {
      _delegationCompletions.remove(_delegationCompletions.keys.first);
    }
    ngApplyDelegationCompletions(subagents, _delegationCompletions);
  }

  void _observeDelegationResult(String name, String id, Object? result) {
    if (name != 'delegate_task') return;
    _observeDelegationRows([
      {
        'role': 'tool',
        'tool_call_id': id,
        'tool_name': name,
        'content': result,
      },
    ]);
  }

  static String? _firstLine(String? text) => ngFirstLine(text);

  // ── Live events ─────────────────────────────────────────────────────

  /// The last item that is not a command card: a command run mid-turn adds
  /// its card under the streaming reply without ending it.
  NgItem? get _lastTurnItem {
    for (var i = items.length - 1; i >= 0; i--) {
      if (items[i] is! NgCommandItem) return items[i];
    }
    return null;
  }

  NgAssistantItem _openReply() {
    final last = _lastTurnItem;
    if (last is NgAssistantItem && last.open) return last;
    final reply = NgAssistantItem(_key('a'));
    items.add(reply);
    return reply;
  }

  bool _isMine(StreamEvent event) {
    final id = event.sessionId;
    if (id != null) {
      if (id == runtimeId || id == storedId) return true;
    }
    if (event.type == 'approval.cancelled') {
      final cancelled = ApprovalCancelledEvent.fromEvent(event);
      if (cancelled == null) return false;
      if (runtimeId != null &&
          cancelled.sessionId.isNotEmpty &&
          cancelled.sessionId == runtimeId) {
        return true;
      }
      if (storedId != null &&
          ((cancelled.storedSessionId.isNotEmpty &&
                  cancelled.storedSessionId == storedId) ||
              (cancelled.sessionId.isNotEmpty &&
                  cancelled.sessionId == storedId))) {
        return true;
      }
      return false;
    }
    if (event.type == 'session.reclaimed') {
      final reclaimed = SessionReclaimedEvent.fromEvent(event);
      if (reclaimed == null) return false;
      // Only unbind when our live runtime is the exact runtime reclaimed,
      // never a newly resumed successor for the same stored chat.
      return runtimeId != null &&
          reclaimed.sessionId.isNotEmpty &&
          reclaimed.sessionId == runtimeId;
    }
    return false;
  }

  /// True while the gateway is hydrating deferred resume history
  /// (`session.resume_progress` with `status: "loading"`).
  bool resumeHydrating = false;

  /// Current `session.resume_progress` phase when [resumeHydrating] is true.
  String? resumeHydrationPhase;

  bool _hydratingResumeRows = false;
  bool _rebindingReclaimed = false;

  // ── Catch-up (Kyllene's ChatSession.catchUp) ──────────────────────────

  /// Legacy (non-authority) gateways number events per gateway process: the
  /// last live event applied (`seq`) and the `gateway.ready` epoch it was
  /// counted in.
  int? _lastSeq;
  String? _seqEpoch;

  /// After a legacy reload found no turn running, turn frames held during
  /// it belong to a turn the transcript already shows: dropped until the
  /// next turn starts. Legacy frames carry no snapshot watermark to fence on.
  bool _legacyDropSettledTurn = false;

  /// The canonical session authority numbers each session's events per
  /// SessionEvents lifetime (`replay_epoch` on its snapshots and frames),
  /// unrelated to the process epoch in `gateway.ready`: the position of the
  /// last event applied, or of the snapshot accepted in its place.
  NgReplayCursor? _cursor;

  /// This session's earlier event streams (a restart, a released stream):
  /// their late frames are dropped, never read as a new stream.
  final Set<String> _retiredEpochs = {};

  /// The open reply is missing part of what its turn streamed (attached
  /// mid-turn, reloaded, or a hole replay could not fill), so the turn's
  /// final text replaces it instead of being spliced after the hole.
  bool _replyGap = false;

  /// Live events held while a catch-up fills a gap, applied after it.
  List<StreamEvent>? _held;

  /// Whether the last turn ended in an error or was stopped, for its
  /// notification.
  bool lastTurnFailed = false;
  bool lastTurnInterrupted = false;

  String? _readyEpoch() {
    final frame = gateway.readyFrame;
    if (frame == null) return null;
    Object? find(Object? m) {
      if (m is! Map) return null;
      return m['replay_epoch'] ?? find(m['payload']) ?? find(m['params']);
    }

    return find(frame)?.toString();
  }

  static String? _frameEpoch(StreamEvent event) {
    final epoch = event.envelope['replay_epoch'];
    return epoch is String && epoch.isNotEmpty ? epoch : null;
  }

  @override
  HelloReplayCursor? get helloReplayCursor {
    final rt = runtimeId;
    if (_disposed || rt == null || rt.isEmpty) return null;
    final cursor = _cursor;
    if (cursor != null) {
      return HelloReplayCursor(
        sessionId: rt,
        lastSeen: cursor.sequence,
        epoch: cursor.epoch,
        profile: gateway.profile,
      );
    }
    final lastSeq = _lastSeq;
    if (lastSeq != null) {
      return HelloReplayCursor(
        sessionId: rt,
        lastSeen: lastSeq,
        epoch: _seqEpoch,
        profile: gateway.profile,
      );
    }
    return null;
  }

  /// Takes a canonical snapshot's watermark as the cursor: frames it covers
  /// are not applied again, and an earlier stream's frames are dropped.
  void _acceptSnapshot(Map<String, dynamic> snapshot) {
    final epoch = snapshot['replay_epoch'];
    final sequence = snapshot['last_sequence'];
    if (epoch is! String || epoch.isEmpty || sequence is! int) return;
    if (sequence < 0) return;
    final next = NgReplayCursor(epoch, sequence);
    final previous = _cursor;
    if (previous != null && previous.epoch != epoch) {
      _retiredEpochs.add(previous.epoch);
    }
    _retiredEpochs.remove(epoch);
    final missed = previous == null
        ? sequence > 0
        : previous.epoch != epoch || previous.sequence < sequence;
    if (snapshot['running'] == true && missed) _replyGap = true;
    _cursor = next;
  }

  void _onEvent(StreamEvent event) {
    if (_disposed || !_isMine(event)) return;
    _deliver(event);
  }

  /// Applies a live event in order: one already applied is skipped, and one
  /// past a gap waits, with those after it, while [_catchUp] fills the gap.
  /// [draining] marks the held events a finished catch-up lets through.
  void _deliver(StreamEvent event, {bool draining = false}) {
    final held = _held;
    if (held != null) {
      held.add(event);
      return;
    }
    if (gateway.sessionAuthority) {
      _deliverCanonical(event, draining: draining);
      return;
    }
    if (draining && _legacyDropSettledTurn) {
      if (event.type == 'message.start') {
        _legacyDropSettledTurn = false;
      } else if (_settledTurnFrames.contains(event.type)) {
        return;
      }
    }
    final seq = event.seq;
    final last = _lastSeq;
    if (seq != null && last != null) {
      if (_seqEpoch != null && _readyEpoch() != _seqEpoch) {
        // The gateway restarted and counts anew: reload rather than trust.
        _held = [event];
        unawaited(_catchUp());
        return;
      }
      if (seq <= last) return;
      if (seq > last + 1) {
        _held = [event];
        unawaited(_catchUp());
        return;
      }
    }
    _applyEvent(event);
  }

  static const _settledTurnFrames = {
    'message.delta',
    'message.interim',
    'message.complete',
    'reasoning.delta',
    'reasoning.available',
    'thinking.delta',
    'tool.start',
    'tool.generating',
    'tool.complete',
    'status.update',
    'turn.end',
    'turn.error',
    'error',
  };

  void _deliverCanonical(StreamEvent event, {required bool draining}) {
    if (event.type == 'session.replay_gap') {
      // The owner retired this socket's subscription (its backlog overflowed)
      // while the socket stayed up: nothing more arrives live until the chat
      // replays what it missed and attaches again.
      _held = [];
      unawaited(_catchUp(resubscribe: true));
      return;
    }
    final seq = event.seq;
    final epoch = _frameEpoch(event);
    final cursor = _cursor;
    if (seq == null || epoch == null || cursor == null) {
      _applyEvent(event);
      return;
    }
    if (epoch != cursor.epoch) {
      // A retired stream's straggler; or, right after a catch-up settled
      // the current stream, a frame from before what it accepted.
      if (draining || _retiredEpochs.contains(epoch)) return;
      _held = [event];
      unawaited(_catchUp());
      return;
    }
    if (seq <= cursor.sequence) return;
    if (seq > cursor.sequence + 1) {
      if (draining) {
        // Past what the catch-up just settled. Never chase it with another
        // catch-up straight away (an owner answering with an older
        // watermark would loop): apply it, and the running reply's final
        // text fills the hole.
        if (running) _replyGap = true;
        _applyEvent(event);
        return;
      }
      _held = [event];
      unawaited(_catchUp());
      return;
    }
    _applyEvent(event);
  }

  /// Catches the open chat up after the app was away: a backgrounded phone
  /// misses live events, and a socket that never reported a drop stays
  /// "connected", so nothing else would fetch what was missed.
  void resync() {
    if (_disposed || runtimeId == null || storedId == null) return;
    if (_held != null || _attaching) return;
    if (!(gateway.socket?.isConnected ?? false)) return;
    _held = [];
    unawaited(_catchUp(foreground: true));
  }

  /// Re-attaches after the socket came back, then fills what was missed.
  Future<void> _reattach() async {
    try {
      if (_disposed) return;
      // The first connect is the chat opening, which reads everything anyway.
      if (!_attachedOnce) {
        await _attach();
        return;
      }
      _held ??= [];
      if (gateway.sessionAuthority && _cursor != null) {
        // Replay first, then attach: the owner bridges whatever it publishes
        // between the two onto this socket.
        await _catchUp(resubscribe: true);
        return;
      }
      await _attach();
      await _catchUp();
    } finally {
      // Caught up after a pause: [running] is current again.
      if (!SystemSleepGate.instance.value) {
        SystemSleepGate.instance.releaseReconcile(this);
      }
    }
  }

  bool _attachedOnce = false;

  /// Replays the events after the cursor from the gateway's ring
  /// (`session.events.since`), then lets held live events through. When the
  /// ring can't (an older gateway, too long away, a restart, a new stream)
  /// the gateway's state is read again ([_reconcile]); a turn that ended
  /// meanwhile still finishes here, so its reply notifies. [resubscribe]
  /// re-attaches after a successful replay, for a retired subscription.
  Future<void> _catchUp({
    bool foreground = false,
    bool resubscribe = false,
  }) async {
    final rt = runtimeId;
    List<StreamEvent>? missed;
    if (rt != null && gateway.sessionAuthority) {
      final cursor = _cursor;
      if (cursor != null) {
        // Folded `client.hello` windows belong to the reconnect that produced
        // them; a later foreground resume on the same socket discards any
        // leftover window and reads live `session.events.since` instead.
        final folded = gateway.takeFoldedReplay(rt);
        if (!foreground && folded != null) {
          final epochMismatch =
              folded.replayEpoch.isNotEmpty &&
              folded.replayEpoch != cursor.epoch;
          if (folded.error == 'not_found' ||
              folded.snapshotRequired ||
              epochMismatch) {
            // Mirror Desktop's json-rpc-gateway.ts:964,1065,1198: drop a gone
            // or epoch-mismatched cursor so future reconnects stop presenting
            // it, and never apply a replay window across an epoch boundary.
            _dropCursor(true);
            missed = null;
          } else if (folded.error != null || folded.truncated) {
            missed = null;
          } else {
            missed = ngParseCanonicalReplay(
              folded.raw,
              rt,
              cursor.epoch,
              cursor.sequence,
            );
          }
        } else {
          try {
            final known = gateway.openRequestIdsFor([rt, storedId]);
            final reply = await gateway.call('session.events.since', {
              'session_id': rt,
              'replay_epoch': cursor.epoch,
              'last_sequence': cursor.sequence,
            });
            missed = ngParseCanonicalReplay(
              reply,
              rt,
              cursor.epoch,
              cursor.sequence,
            );
            gateway.reconcileOpenRequests(
              reply['open_requests'],
              known: known,
              listsPrompts: false,
            );
          } catch (_) {
            missed = null; // replay unavailable, or the link went again
          }
        }
      }
    } else if (rt != null) {
      final from = _lastSeq;
      if (from != null && _seqEpoch == _readyEpoch()) {
        try {
          final known = gateway.openRequestIdsFor([rt, storedId]);
          final reply = await gateway.call('session.events.since', {
            'session_id': rt,
            'last_seen': from,
          });
          missed = ngParseReplay(reply, rt, from, _seqEpoch);
          gateway.reconcileOpenRequests(reply['open_requests'], known: known);
        } catch (_) {
          missed = null; // older gateway, or the link went again
        }
      }
    }
    if (_disposed) return;
    if (missed != null) {
      final socket = gateway.socket;
      for (final e in missed) {
        // A question or approval asked while this chat was away comes back
        // only as a replayed frame: show it (or take it down) like a live one.
        socket?.replayPromptEvent(e);
        _applyEvent(e);
      }
      if (resubscribe) await _attach();
    } else {
      await _reconcile(foreground: foreground);
    }
    if (_disposed) return;
    final held = _held ?? const <StreamEvent>[];
    _held = null;
    for (final e in held) {
      _deliver(e, draining: true);
    }
    _legacyDropSettledTurn = false;
    _changed();
  }

  /// Reads the gateway's own state when the missed events can't be
  /// replayed: whether the turn still runs and what waits on the user
  /// (`session.resume`), then the transcript — unless, back in sight
  /// mid-turn, the live reply is kept because the transcript has none of
  /// what it streamed. Nothing on screen changes until the reads are in; if
  /// either fails the live view stays and the next resync tries again.
  /// Nothing is ever sent again from here.
  Future<void> _reconcile({required bool foreground}) async {
    final id = storedId;
    final rt = runtimeId;
    final canonical = gateway.sessionAuthority;
    final wasRunning = running;
    final shownGeneration = _executionGeneration;
    if (id == null) {
      _dropCursor(canonical);
      return;
    }
    // The same window as shown, so a long scroll back isn't lost.
    final limit = max(ngHistoryPage, _rowIds.length).clamp(1, 500);
    Map<String, dynamic>? snapshot;
    List<Map<String, dynamic>>? rows;
    // Requests cached when the read started: the reply settles only these.
    var known = const <String>{};
    try {
      if (rt != null) {
        known = gateway.openRequestIdsFor([rt, id]);
        snapshot = await gateway.call('session.resume', {
          'session_id': id,
          'source': 'desktop',
          'omit_messages': true,
          'defer_history': true,
          // The canonical resume model forbids inline_images (#291).
          if (!canonical) 'inline_images': false,
        });
      }
      if (_disposed) return;
      final nowRunning = snapshot == null
          ? running
          : snapshot['running'] == true;
      // A canonical owner names its claim: a newer turn running now is not
      // the reply on screen, so that one is reloaded, never continued.
      final sameTurn =
          !canonical ||
          snapshot == null ||
          snapshot['execution_generation'] == shownGeneration;
      if (!(foreground && wasRunning && nowRunning && sameTurn)) {
        rows = await _fetchRows(id, limit: limit);
      }
      if (_disposed) return;
    } catch (_) {
      // Nothing was admitted. Live events still come, and whatever this
      // left out of the running reply is a hole its final text fills.
      if (_disposed) return;
      if (running) _replyGap = true;
      _dropCursor(canonical);
      return;
    }
    if (snapshot != null) {
      _withAuthority(snapshot);
      runtimeId = snapshot['session_id']?.toString() ?? runtimeId;
      running = snapshot['running'] == true;
      _restoreTurnClock(snapshot);
      _withInfo(snapshot['info']);
      if (canonical) {
        _acceptSnapshot(snapshot);
      } else {
        _lastSeq = null;
      }
      // A question asked while the app was away comes back only here, and
      // one answered on another device is dropped only here.
      final open = snapshot['open_requests'];
      gateway.reconcileOpenRequests(open, known: known);
      if (open is List && open.isNotEmpty) {
        for (final pending in gateway.openRequests.values.toList()) {
          _onServerRequest(pending);
        }
      }
    } else {
      _dropCursor(canonical);
    }
    if (rows == null) {
      // Back mid-turn and it still runs: the live reply stays as it shows.
      // What streamed while away is a hole its final text fills (a canonical
      // snapshot said whether there was one).
      if (running && (!canonical || snapshot == null)) _replyGap = true;
      return;
    }
    final keepQueued = List.of(queued);
    _setRows(rows, limit);
    queued
      ..clear()
      ..addAll(keepQueued);
    if (running) {
      _openReply();
      _replyGap = true;
    } else {
      if (!canonical) _legacyDropSettledTurn = true;
      if (wasRunning) {
        // It ended while the app was away. The resume snapshot says the turn
        // is over but carries no outcome field, so a failed or stopped turn
        // cannot be told from a clean one here; the reset at least keeps the
        // previous turn's flags from leaking into this turn's notification.
        lastTurnFailed = false;
        lastTurnInterrupted = false;
        _finishTurn();
      }
    }
  }

  void _dropCursor(bool canonical) {
    if (canonical) {
      _cursor = null;
    } else {
      _lastSeq = null;
    }
  }

  void _applyEvent(StreamEvent event) {
    final seq = event.seq;
    if (seq != null) {
      if (gateway.sessionAuthority) {
        final epoch = _frameEpoch(event);
        if (epoch != null) _cursor = NgReplayCursor(epoch, seq);
      } else {
        _lastSeq = seq;
        _seqEpoch = _readyEpoch();
      }
    }
    final p = event.data;
    _adoptExecutionGeneration(
      event.envelope['execution_generation'] ?? p['execution_generation'],
    );
    String? s(String key) {
      final v = p[key];
      return v?.toString();
    }

    String? pureStreamDeltaKey;
    switch (event.type) {
      case 'message.start':
        // A new turn hasn't planned yet; the last plan is from before.
        final starting = !running;
        if (starting) hostBrowserUse = null;
        todosLive = todosLive && running;
        running = true;
        _replyGap = false;
        error = null;
        if (starting) {
          turnStartedAt ??= DateTime.now();
          _captureGitTurnBaseline();
        }
        if (!viewingHistoryWindow) {
          for (final item in items.whereType<NgUserItem>()) {
            item.pending = false;
          }
          _openReply();
        }
      case 'message.delta':
        final chunk = s('text');
        if (chunk != null && chunk.isNotEmpty) {
          final existing =
              !viewingHistoryWindow &&
                  running &&
                  thinkingFrame == null &&
                  items.isNotEmpty &&
                  items.last is NgAssistantItem
              ? items.last as NgAssistantItem
              : null;
          if (existing != null && existing.open && existing.text.isNotEmpty) {
            existing.text += chunk;
            pureStreamDeltaKey = existing.key;
          } else {
            if (!viewingHistoryWindow) _openReply().text += chunk;
            running = true;
            thinkingFrame = null;
          }
        }
      case 'message.interim':
        if (p['already_streamed'] != true && !viewingHistoryWindow) {
          final chunk = s('text');
          if (chunk != null && chunk.isNotEmpty) {
            _openReply().text += '$chunk\n\n';
          }
        }
      case 'reasoning.delta' || 'reasoning.available':
        final chunk = s('text');
        if (chunk != null && !viewingHistoryWindow) {
          // Like message.delta: more reasoning onto the already-open reply
          // whose reasoning is already showing changes no row, so the view
          // may rebuild only that reply.
          final existing =
              event.type == 'reasoning.delta' &&
                  chunk.isNotEmpty &&
                  running &&
                  thinkingFrame == null &&
                  items.isNotEmpty &&
                  items.last is NgAssistantItem
              ? items.last as NgAssistantItem
              : null;
          if (existing != null &&
              existing.open &&
              existing.reasoning.isNotEmpty) {
            existing.reasoning += chunk;
            pureStreamDeltaKey = existing.key;
          } else {
            _openReply().reasoning += chunk;
          }
        }
      case 'thinking.delta':
        final frame = s('text')?.trim();
        if (frame != null && frame.isNotEmpty) thinkingFrame = frame;
      case 'tool.start':
        final id = s('tool_id');
        if (id == null) return;
        final toolName = s('name') ?? 'tool';
        final toolDetail =
            s('context') ?? s('preview') ?? ngArgsPreview(p['args']);
        if (!viewingHistoryWindow) {
          final reply = _openReply();
          reply.tools.removeWhere((t) => t.id == id);
          reply.addTool(
            NgTool(
              id: id,
              name: toolName,
              detail: toolDetail,
              running: true,
              input: ngCapStored(ngBoundedToolJson(s('args_text'), p['args'])),
              startedAt: DateTime.now(),
            ),
          );
        }
        _noteHostBrowserUse(toolName, toolDetail ?? '');
        running = true;
        thinkingFrame = null;
      case 'tool.generating':
        final name = s('name');
        if (name != null) thinkingFrame = ngL.ng_preparing(name);
      case 'tool.complete':
        final id = s('tool_id');
        if (id == null) return;
        final result = p['result'];
        if (viewingHistoryWindow) {
          _observeDelegationResult(
            s('name') ?? 'tool',
            id,
            result ?? s('result_text'),
          );
          kanban.observeToolCall(
            name: s('name') ?? 'tool',
            args: p['args'],
            result: result ?? s('result_text'),
          );
          break;
        }
        NgTool? tool;
        for (final item in items.reversed) {
          if (item is NgAssistantItem) {
            for (final t in item.tools) {
              if (t.id == id) tool = t;
            }
            if (tool != null) break;
          }
        }
        tool ??= () {
          final t = NgTool(id: id, name: s('name') ?? 'tool');
          _openReply().addTool(t);
          return t;
        }();
        _observeDelegationResult(
          s('name') ?? tool.name,
          id,
          result ?? s('result_text'),
        );
        tool.running = false;
        tool.finishedAt = DateTime.now();
        tool.summary = s('summary') ?? tool.summary;
        final d = p['duration_s'];
        tool.durationSeconds = d is num ? d.toDouble() : tool.durationSeconds;
        tool.output = ngCapStored(
          ngBoundedToolJson(
                s('result_text'),
                result is String ? null : result,
              ) ??
              (result is String ? result : tool.output),
        );
        tool.failed =
            result is Map &&
            (result['success'] == false || result['error'] != null);
        kanban.observeToolCall(
          name: s('name') ?? tool.name,
          args: p['args'] ?? tool.input,
          result: result ?? s('result_text'),
        );
      case 'status.update':
        final text = s('text');
        status = text == null || text.trim().isEmpty ? null : text;
      case 'session.usage':
        promptCacheWarmUntil = NgUsage.cacheDeadline(p, promptCacheWarmUntil);
        usage = NgUsage.parse(p['usage']) ?? usage;
      case 'todo.updated':
        _withTodos(NgTodoList.parse(p));
      case 'subagent.spawn_requested' ||
          'subagent.start' ||
          'subagent.progress' ||
          'subagent.thinking' ||
          'subagent.tool' ||
          'subagent.complete':
        final wasLive = subagents.any((a) => a.status.live);
        final agent = ngApplySubagentEvent(subagents, event.type, p);
        if (!wasLive && agent != null && agent.status.live) {
          subagentBatchStart = agent.startedAt;
        }
        ngApplyDelegationCompletions(subagents, _delegationCompletions);
        _trimSubagents();
      case 'session.control.update':
        if (p.containsKey('control')) {
          _withControl(NgSessionControl.parse(p['control']));
        }
      case 'session.updated':
        _adoptRevision(p['revision']);
        if (p['operation'] == 'model' &&
            p['status'] == 'confirmation_required') {
          final committedModel = _nonEmptyString(p['committed_model']);
          if (committedModel != null) model = committedModel;
          final committedProvider = _nonEmptyString(p['committed_provider']);
          if (committedProvider != null) provider = committedProvider;
          final confirmMsg =
              _nonEmptyString(p['confirm_message']) ??
              _nonEmptyString(p['warning']);
          if (confirmMsg != null) error = confirmMsg;
          final token = p['confirm']?.toString();
          final payload = p['payload'];
          final targetModel = payload is Map
              ? payload['model']?.toString()
              : null;
          final targetProvider = payload is Map
              ? payload['provider']?.toString() ?? ''
              : '';
          if (token != null &&
              token.isNotEmpty &&
              targetModel != null &&
              targetModel.isNotEmpty) {
            _modelConfirmationKey = '$targetProvider/$targetModel';
            _modelConfirmationToken = token;
            _modelConfirmationSent = false;
          }
        } else if (p['operation'] == 'model' && p['status'] == 'refused') {
          final committedModel = _nonEmptyString(p['model']);
          if (committedModel != null) model = committedModel;
          final committedProvider = _nonEmptyString(p['provider']);
          if (committedProvider != null) provider = committedProvider;
          final reason =
              _nonEmptyString(p['message']) ?? _nonEmptyString(p['reason']);
          if (reason != null) error = reason;
        } else {
          _withInfo(p['info']);
          final updatedModel = _nonEmptyString(p['model']);
          if (updatedModel != null) model = updatedModel;
          final updatedProvider = _nonEmptyString(p['provider']);
          if (updatedProvider != null) provider = updatedProvider;
        }
      case 'session.info':
        _adoptRevision(p['revision'], authoritative: true);
        _withInfo(p);
      case 'session.title':
        final t = s('title');
        if (t != null && t.trim().isNotEmpty) title = t;
      case 'notice':
        final message = s('message')?.trim();
        if (message != null && message.isNotEmpty) {
          _observeDelegationCompletion({'role': 'user', 'content': message});
          _addNotice(message);
        }
      case 'error':
        error = s('message') ?? ngL.ng_the_turn_failed;
        turnFailure = FailureSurface.parse(
          p['surface'] ?? p['error_surface'] ?? p,
        );
        lastTurnFailed = true;
        lastTurnInterrupted = false;
        _finishTurn(failed: true);
      case 'message.complete' || 'turn.end':
        final live = running;
        if (!viewingHistoryWindow) {
          final reply = _openReply();
          final text = s('text');
          if (text != null &&
              (reply.text.isEmpty || _replyGap && text.trim().isNotEmpty)) {
            reply.text = text;
          }
          final u = NgUsage.parse(p['usage']);
          if (u != null) {
            reply.inputTokens = u.input;
            reply.outputTokens = u.output;
          }
          reply.time = DateTime.now();
        }
        promptCacheWarmUntil = NgUsage.cacheDeadline(p, promptCacheWarmUntil);
        final outcome = s('status');
        lastTurnFailed = outcome == 'error';
        lastTurnInterrupted = outcome == 'interrupted';
        _finishTurn(failed: lastTurnFailed);
        // The in-app cue for a live reply that finished here (Desktop plays
        // it on message.complete); a stopped or failed turn has none.
        if (live && !lastTurnFailed && !lastTurnInterrupted) {
          CompletionCuePlayer.instance.turnFinished(
            '${gateway.connection.id}|${storedId ?? runtimeId}',
          );
        }
        if (!viewingHistoryWindow) unawaited(_adoptPersistedIds());
      case 'turn.error':
        error = s('message') ?? ngL.ng_the_turn_failed;
        lastTurnFailed = true;
        lastTurnInterrupted = false;
        _finishTurn(failed: true);
        unawaited(_adoptPersistedIds());
      case 'request.cancel':
        final id = s('id') ?? s('request_id') ?? s('prompt_id');
        if (id != null) {
          gateway.forgetRequest(id);
          if (request?.request.id == id) request = null;
          _surfacePendingRequest();
        }
      case 'approval.cancelled':
        final cancelled = ApprovalCancelledEvent.fromEvent(event);
        final current = request;
        if (cancelled != null &&
            current != null &&
            current.kind == NgRequestKind.approval &&
            current.request.method == 'approval') {
          final reqId = current.request.id;
          final queueId = current.request.params['request_id']
              ?.toString()
              .trim();
          final matches =
              cancelled.requestIds.isEmpty ||
              cancelled.requestIds.contains(reqId) ||
              (queueId != null && cancelled.requestIds.contains(queueId));
          if (matches) {
            gateway.forgetRequest(reqId);
            request = null;
            _surfacePendingRequest();
            gateway.noteChatActivityChanged();
          }
        }
      case 'session.reclaimed':
        final reclaimed = SessionReclaimedEvent.fromEvent(event);
        if (reclaimed != null &&
            runtimeId != null &&
            reclaimed.sessionId == runtimeId) {
          // Mirror Desktop's lifecycle.ts:197-239: drop the dead runtime and
          // any prompt bound to it while keeping the visible transcript intact,
          // then quietly re-bind from the stored session if connected.
          runtimeId = null;
          _executionGeneration = null;
          _dropCursor(gateway.sessionAuthority);
          _seqEpoch = null;
          running = false;
          resumeHydrating = false;
          resumeHydrationPhase = null;
          if (request != null) {
            gateway.forgetRequest(request!.request.id);
            request = null;
          }
          gateway.noteChatActivityChanged();
          if (storedId != null && !_attaching && gateway.state.isConnected) {
            unawaited(_rebindAfterReclaim());
          }
        }
      case 'session.resume_progress':
        final progress = SessionResumeProgressEvent.fromEvent(event);
        if (progress == null) return;
        switch (progress.status) {
          case ResumePhaseStatus.loading:
            resumeHydrating = true;
            resumeHydrationPhase = progress.phase;
          case ResumePhaseStatus.complete:
            resumeHydrating = false;
            resumeHydrationPhase = null;
            final expected = progress.messageCount;
            if (storedId != null &&
                progress.phase == 'history' &&
                expected != null &&
                expected > _rowIds.length) {
              unawaited(_hydrateAfterResumeComplete());
            }
          case ResumePhaseStatus.failed:
            resumeHydrating = false;
            resumeHydrationPhase = null;
            error = progress.message ?? ngL.ng_h1ev_restore_history_failed;
            // The gateway discards the failed live session entry
            // (`session_registry.py:641`); drop the dead runtime binding.
            runtimeId = null;
            _executionGeneration = null;
            _dropCursor(gateway.sessionAuthority);
            running = false;
        }
      case 'btw.complete' || 'background.complete':
        // Desktop's dispatcher: the answer to /btw or /background arrives
        // only as this event on the session that asked, so it is the one
        // place it can be shown. A replay of the same answer is not another.
        final answer = SideAnswer.fromEvent(event.type, p);
        if (answer == null || !_sideAnswers.add(answer.identity)) return;
        if (event.type == 'background.complete') {
          _observeDelegationCompletion({
            'role': 'user',
            'content': answer.text,
          });
        }
        items.add(
          NgCommandItem(_key('c'), answer.header, time: DateTime.now())
            ..output = answer.text
            ..running = false,
        );
      case 'connection.request' || 'connection.update':
        final next = CatalogOperation.merge(
          catalog,
          p,
          opens: event.type == 'connection.request',
        );
        if (identical(next, catalog)) return;
        catalog = next;
      case 'preview.open':
        final platform = AgentBrowserPlatform.instance;
        if (platform.isParkedBuild) return;
        if (!draftOwnerCurrent || receiveOwner?.call() == false) return;
        final rawUrl = s('url') ?? '';
        final label = (s('label') ?? '').trim();
        final localHtml = GatewayHtmlPreviewTarget.tryParse(rawUrl);
        if (localHtml != null) {
          if (localHtml.isRelative &&
              (storedId == null || storedId!.trim().isEmpty)) {
            _addNotice(ngL.release_preview_page_unreadable);
            break;
          }
          agentBrowserConsentPrompt = null;
          agentBrowserUnsupportedNotice = null;
          agentBrowser.close();
          unawaited(gatewayHtmlPreview.open(localHtml, label: label));
          break;
        }
        final validated = AgentBrowserUrl.validate(rawUrl);
        if (validated.uri == null) {
          final msg = validated.error ?? 'Ares can only open web pages.';
          _addNotice(msg);
          break;
        }
        final targetUrl = validated.uri!.toString();
        if (!platform.isSupportedPlatform) {
          _gatewayHtmlPreview?.close();
          agentBrowserUnsupportedNotice = (url: targetUrl, label: label);
          break;
        }
        if (!AgentBrowserPlatform.enabledNotifier.value) {
          if (!_agentBrowserConsentDeclined) {
            agentBrowserConsentPrompt = (url: targetUrl, label: label);
          }
          break;
        }
        _gatewayHtmlPreview?.close();
        agentBrowserConsentPrompt = null;
        agentBrowserUnsupportedNotice = null;
        unawaited(agentBrowser.openUrl(targetUrl, label: label));
      case 'preview.close':
        final closeUrl = s('url') ?? '';
        if (agentBrowserConsentPrompt != null &&
            AgentBrowserUrl.matchesCloseTarget(
              closeUrl,
              agentBrowserConsentPrompt!.url,
            )) {
          agentBrowserConsentPrompt = null;
        }
        if (agentBrowserUnsupportedNotice != null &&
            AgentBrowserUrl.matchesCloseTarget(
              closeUrl,
              agentBrowserUnsupportedNotice!.url,
            )) {
          agentBrowserUnsupportedNotice = null;
        }
        agentBrowser.close(url: closeUrl);
        _gatewayHtmlPreview?.close(target: closeUrl);
      default:
        return;
    }
    // Terminal/lifecycle events notify immediately; streaming deltas coalesce.
    switch (event.type) {
      case 'message.complete' ||
          'turn.end' ||
          'error' ||
          'turn.error' ||
          'request.cancel' ||
          'approval.cancelled' ||
          'session.reclaimed' ||
          'session.resume_progress' ||
          'connection.request' ||
          'connection.update' ||
          'preview.open' ||
          'preview.close' ||
          'message.start' ||
          'session.updated' ||
          'session.info' ||
          'session.title' ||
          'btw.complete' ||
          'background.complete' ||
          'notice':
        _changedNow();
      default:
        if (pureStreamDeltaKey != null) {
          _changedStreamDelta(pureStreamDeltaKey);
        } else {
          _changed();
        }
    }
  }

  /// Re-attaches a chat whose live runtime was reclaimed (`session.reclaimed`)
  /// without discarding its rendered transcript or navigating away.
  Future<void> _rebindAfterReclaim() async {
    if (_disposed || _rebindingReclaimed || storedId == null) return;
    _rebindingReclaimed = true;
    try {
      await _attach();
    } catch (_) {
      // Next interaction or reconnect will attach on demand.
    } finally {
      _rebindingReclaimed = false;
    }
  }

  /// Fetches the hydrated transcript once `session.resume_progress` reports
  /// `phase: "history", status: "complete"` with more rows than currently held.
  Future<void> _hydrateAfterResumeComplete() async {
    final id = storedId;
    if (_disposed || _hydratingResumeRows || id == null) return;
    _hydratingResumeRows = true;
    try {
      final limit = max(ngHistoryPage, _rowIds.length).clamp(1, 500);
      final rows = await _fetchRows(id, limit: limit);
      if (_disposed || storedId != id || rows.isEmpty) return;
      final keepQueued = List.of(queued);
      _setRows(rows, limit);
      queued
        ..clear()
        ..addAll(keepQueued);
      _changedNow();
    } catch (_) {
      // Keep the current transcript intact if the refresh fails.
    } finally {
      _hydratingResumeRows = false;
    }
  }

  /// Takes a plan snapshot unless an older one arrived late.
  void _withTodos(NgTodoList? list) {
    if (list == null) return;
    final current = todos;
    if (current != null && list.revision < current.revision) return;
    todos = list.items.isEmpty ? null : list;
    todosLive = running;
  }

  /// Takes a control snapshot; an unchanged revision changes nothing.
  void _withControl(NgSessionControl? next) {
    final current = control;
    if (next != null &&
        current != null &&
        next.revision.isNotEmpty &&
        next.revision == current.revision) {
      return;
    }
    control = next;
  }

  /// Reads the session's goal, loop and heartbeat once, since
  /// `session.resume` doesn't carry them; later changes arrive as
  /// `session.control.update` events. A gateway without the method hides it.
  Future<void> refreshControl() async {
    final id = runtimeId;
    if (id == null || _controlUnsupported || _disposed) return;
    final before = control;
    try {
      final result = await gateway.call('session.control.read', {
        'session_id': id,
      });
      if (_disposed || !identical(control, before)) return;
      if (result.containsKey('control')) {
        _withControl(NgSessionControl.parse(result['control']));
        _changed();
      }
    } on JsonRpcError catch (e) {
      if (e.code == -32601) _controlUnsupported = true;
    } catch (_) {
      // Best effort: the strip stays as it was.
    }
  }

  /// Finished subagents beyond the newest 100 go; live ones stay.
  void _trimSubagents() {
    var finished = subagents.where((a) => !a.status.live).length;
    while (finished > 100) {
      subagents.remove(subagents.firstWhere((a) => !a.status.live));
      finished--;
    }
  }

  /// Subagents already running when this chat attached; their events only
  /// cover what comes next.
  Future<void> refreshSubagents() async {
    final id = runtimeId;
    if (id == null || _disposed) return;
    try {
      final result = await gateway.call('subagent.list', {'session_id': id});
      if (_disposed) return;
      final wasLive = subagents.any((a) => a.status.live);
      ngApplySubagentSnapshots(subagents, result['subagents']);
      if (!wasLive && subagents.any((a) => a.status.live)) {
        subagentBatchStart = subagents
            .where((a) => a.status.live)
            .map((a) => a.startedAt)
            .reduce((a, b) => a.isBefore(b) ? a : b);
      }
      ngApplyDelegationCompletions(subagents, _delegationCompletions);
      _changed();
    } catch (_) {
      // Best effort: older gateways have no list; events still arrive.
    }
  }

  /// Stops one running subagent (`subagent.interrupt`).
  Future<void> stopSubagent(NgSubagent agent) async {
    final id = runtimeId;
    if (id == null) return;
    try {
      await gateway.call('subagent.interrupt', {
        'session_id': id,
        'subagent_id': agent.id,
      });
    } catch (e) {
      error = ngL.ng_couldn_t_stop(_clean(e));
      _changed();
    }
  }

  /// Runs one `session.control` action (pause a goal, add a sub-goal, ...)
  /// and applies the snapshot it returns. A resumed goal's kickoff goes out
  /// as a prompt, queued behind a running turn. Returns whether it worked;
  /// on failure [controlError] says why.
  Future<bool> runControl(
    NgControlAction action, {
    String? text,
    int? index,
  }) async {
    if (controlBusy != null) return false;
    // The canonical authority's closed action set has goal/loop/subgoal,
    // not the legacy heartbeat controls. Never send a known-invalid mutation.
    if (gateway.sessionAuthority && action.wire.startsWith('heartbeat.')) {
      controlError = ngL.ng_wire_method_unavailable(action.wire);
      _changed();
      return false;
    }
    controlBusy = action;
    controlError = null;
    _changed();
    try {
      await _ensureSession();
      final before = control;
      final result = await gateway.call('session.control', {
        'session_id': runtimeId,
        'action': action.wire,
        if (text != null)
          'args': {'text': text}
        else if (index != null)
          'args': {'index': index},
      });
      if (identical(control, before) && result.containsKey('control')) {
        _withControl(NgSessionControl.parse(result['control']));
      }
      final dispatch = result['dispatch'];
      if (dispatch is Map && dispatch['type'] == 'send') {
        final message = dispatch['message']?.toString().trim() ?? '';
        if (message.isNotEmpty) {
          if (running) {
            enqueue(message);
          } else {
            unawaited(send(message));
          }
        }
      }
      return true;
    } catch (e) {
      controlError = _clean(e);
      return false;
    } finally {
      controlBusy = null;
      _changed();
    }
  }

  /// Ends the turn. After a failure, queued prompts wait for the user rather
  /// than being sent into the same error.
  void _finishTurn({bool failed = false}) {
    for (final item in items) {
      if (item is NgAssistantItem) {
        if (item.open) item.time ??= DateTime.now();
        item.open = false;
        for (final t in item.tools) {
          t.running = false;
        }
      }
    }
    // Drop the empty reply a cancelled turn leaves behind.
    final last = _lastTurnItem;
    if (last is NgAssistantItem && last.isEmpty) items.remove(last);
    running = false;
    _replyGap = false;
    todosLive = false;
    status = null;
    thinkingFrame = null;
    turnStartedAt = null;
    final pending = request;
    if (pending == null ||
        pending.kind != NgRequestKind.clarify ||
        !gateway.awaitsAnswer(pending.request.id)) {
      request = null;
    }
    kanban.turnEnded();
    onTurnFinished?.call();
    // The goal's judge runs after the turn; pick up its verdict.
    if (control?.goal != null) unawaited(refreshControl());
    if (failed && queued.isNotEmpty) localQueuePaused = true;
    _scheduleLocalDrain();
  }

  // These are this client's unsent entries, never admissions copied back
  // from the owner. Recheck at dispatch: a pause/removal may win the tick.
  NgQueued? _nextLocalDrain() {
    for (final row in queued) {
      if (row.key == editingLocalKey) continue;
      return row;
    }
    return null;
  }

  void _scheduleLocalDrain() {
    if (_drainScheduled ||
        localQueuePaused ||
        running ||
        _nextLocalDrain() == null) {
      return;
    }
    _drainScheduled = true;
    scheduleMicrotask(() {
      _drainScheduled = false;
      if (!draftOwnerCurrent || localQueuePaused || running) return;
      final next = _nextLocalDrain();
      if (next == null) return;
      queued.remove(next);
      unawaited(
        send(
          next.text,
          display: next.display,
          attachments: next.attachments,
          composerImageText: next.composerImageText,
        ),
      );
    });
  }

  void beginLocalEdit(NgQueued row) {
    if (_disposed || !draftOwnerCurrent) return;
    editingLocalKey = row.key;
  }

  void endLocalEdit(NgQueued row) {
    if (editingLocalKey == row.key) editingLocalKey = null;
    if (_disposed) return;
    _scheduleLocalDrain();
    _changed();
  }

  void setLocalQueuePaused(bool paused) {
    if (!draftOwnerCurrent) return;
    if (paused && queued.isEmpty) return;
    localQueuePaused = paused;
    if (!paused) _scheduleLocalDrain();
    _changed();
  }

  void editLocalQueue(NgQueued original, String text) {
    final trimmed = text.trim();
    if (!draftOwnerCurrent ||
        (trimmed.isEmpty && original.attachments.isEmpty) ||
        original.display != null) {
      return;
    }
    final index = queued.indexOf(original);
    if (index < 0) {
      if (!queued.any((row) => row.key == original.key)) {
        error = ngL.release_chat_unsent_prompt_gone;
        _changed();
      }
      return;
    }
    queued[index] = NgQueued(
      original.key,
      trimmed,
      attachments: original.attachments,
      composerImageText: original.attachments.isNotEmpty ? trimmed : null,
    );
    _changed();
  }

  /// Drops the request [id] once it was answered elsewhere (a notification,
  /// another device) or withdrawn.
  void forgetRequest(String id) {
    if (request?.request.id != id) return;
    request = null;
    _surfacePendingRequest();
    gateway.noteChatActivityChanged();
    _changed();
  }

  void _onServerRequest(NgServerRequest req) {
    if (_disposed || !draftOwnerCurrent || receiveOwner?.call() == false) {
      return;
    }
    final id = req.sessionId;
    if (id == null ||
        (id != runtimeId && id != storedId && !_continuationIds.contains(id))) {
      return;
    }
    if (PhoneToolRequestBroker.handles(req)) {
      _acceptPhoneTool(req);
      return;
    }
    // The same request delivered again (a re-attach, a replay) keeps the
    // card as it is, with whatever the user already picked or typed.
    if (request?.request.id == req.id) return;
    final parsed = NgInputRequest.parse(req);
    if (parsed == null) return;
    request = parsed;
    gateway.noteChatActivityChanged();
    _changedNow();
  }

  // ── Actions ─────────────────────────────────────────────────────────

  Future<void> _ensureSession() async {
    if (_disposed || sendOwner?.call() == false) {
      throw StateError(ngL.ng_the_gateway_connection_dropped_try_again);
    }
    if (runtimeId != null && storedId != null) return;
    // A missing or refused runtime binding is never permission to create a
    // different chat. This also joins an initial attach still in flight.
    if (storedId != null) {
      await _attach();
      if (_disposed || runtimeId == null) {
        throw StateError(ngL.ng_the_gateway_connection_dropped_try_again);
      }
      return;
    }
    if (_createUncertain) throw StateError(ngL.ng_project_create_uncertain);
    if (_creatingSession) {
      throw StateError(ngL.ng_connecting);
    }
    _creatingSession = true;
    _changed();
    try {
      await gateway.connected();
      if (_disposed || sendOwner?.call() == false) {
        throw StateError(ngL.ng_the_gateway_connection_dropped_try_again);
      }
      final cwd = workingDirectory;
      final pickedModel = _pickedModel;
      final pickedProvider = _pickedProvider;
      final pickedEffort = _pickedEffort;
      late final Map<String, dynamic> result;
      try {
        result = await gateway.call('session.create', {
          // CanonicalCreateParams.source refuses the legacy 'desktop' hint on
          // the authority route; 'gui' is the canonical graphical surface (#291).
          'source': gateway.sessionAuthority ? 'gui' : 'desktop',
          if (inlineBotChild) ...{
            'title': title,
            'hidden': true,
            'follow_profile_config': true,
          },
          if (cwd != null && cwd.trim().isNotEmpty) ...{
            'cwd': cwd,
            // Current legacy + canonical contracts declare this. Older closed
            // validators reject before the handler: fail visibly, NEVER retry
            // without provenance and silently run in a named profile's default.
            'cwd_explicit': true,
          },
          'model': ?pickedModel,
          if (pickedProvider != null && pickedProvider.trim().isNotEmpty)
            'provider': pickedProvider,
          if (pickedEffort != null)
            if (gateway.sessionAuthority)
              'reasoning': pickedEffort
            else
              'reasoning_effort': pickedEffort,
        });
      } on JsonRpcError catch (error) {
        // Only pre-handler validation/method refusals prove no create ran.
        // An internal RPC error may have happened after a session was minted.
        if (!{-32601, -32602, 4000}.contains(error.code)) {
          _createUncertain = true;
        }
        rethrow;
      } catch (_) {
        _createUncertain = true; // A timeout/disconnect may have created it.
        rethrow;
      }
      // A scope switch can dispose this owner while the gateway creates it.
      // Do not publish IDs, call its parent, or submit a prompt after that.
      if (_disposed) {
        throw StateError(ngL.ng_the_gateway_connection_dropped_try_again);
      }
      _withAuthority(result);
      // A canonical create attaches with the same snapshot a resume returns.
      if (gateway.sessionAuthority && _cursor == null) _acceptSnapshot(result);
      runtimeId = result['session_id']?.toString();
      storedId = result['stored_session_id']?.toString() ?? runtimeId;
      if (runtimeId == null || storedId == null) {
        _createUncertain = true;
        throw StateError(ngL.ng_project_create_uncertain);
      }
      final info = result['info'];
      final actualCwd = info is Map ? info['cwd']?.toString() : null;
      if (cwd != null &&
          actualCwd != null &&
          cwd.replaceFirst(_trailingPathSlashRe, '') !=
              actualCwd.replaceFirst(_trailingPathSlashRe, '')) {
        error = ngL.ng_project_cwd_fallback(actualCwd);
      }
      if (runtimeId != null) gateway.bindRuntime(runtimeId!, storedId!);
      // Created just now: there is nothing on the board to look for yet.
      kanban.setChat(primaryId: storedId, discover: false);
      final storedDraft = result['stored_session_id'];
      if (draftOwnerCurrent &&
          storedDraft is String &&
          storedDraft.isNotEmpty) {
        gateway.draftPresentation.bind(draftKey, storedDraft);
      }
      _withInfo(result['info']);
      if (storedId != null) onCreated?.call(storedId!);
      _pickedModel = null;
      _pickedProvider = null;
      _pickedEffort = null;
      if (pickedModel != null) {
        final info = result['info'];
        final actualModel = info is Map ? info['model']?.toString() : null;
        if (actualModel != null && actualModel != pickedModel) {
          final message = ngL.ng_gateway_kept_default_model(actualModel);
          error = message;
          _changed();
          throw StateError(message);
        }
      }
    } finally {
      _creatingSession = false;
      _changed();
    }
  }

  String? _pickedModel;
  String? _pickedProvider;
  String? _pickedEffort;

  /// Attaches one draft the way Kyllene does and returns the `@file`
  /// reference the prompt must carry, or null for an image, which the
  /// gateway queues onto the next prompt itself:
  ///
  /// * an image up to [ngMaxInlineAttachmentBytes] goes inline with
  ///   `image.attach_bytes`, so the model sees it as an image;
  /// * any other file up to that size goes inline with `file.attach`;
  /// * anything larger streams over HTTP to `/api/files/upload-stream` (up
  ///   to 100 MB) and is attached by its path there, then removed.
  Future<String?> _upload(
    AttachmentDraft draft,
    List<String> queued,
    List<Map<String, String>> canonicalImages,
    void Function() checkOwner,
  ) async {
    draft.status = AttachmentDraftStatus.uploading;
    draft.error = null;
    _changed();
    try {
      if (draft.byteLength > ngMaxInlineAttachmentBytes) {
        final ref = await _uploadStaged(draft);
        draft
          ..status = AttachmentDraftStatus.attached
          ..refText = ref;
        return ref;
      }
      if (draft.isImage) {
        final staged = gateway.sessionAuthority;
        final bytes = await File(draft.cachedPath).readAsBytes();
        checkOwner();
        final result = await gateway.call('image.attach_bytes', {
          'session_id': runtimeId,
          'content_base64': base64Encode(bytes),
          'filename': draft.name,
        }, timeout: const Duration(minutes: 2));
        if (result['attached'] != true) {
          throw StateError(
            result['message']?.toString() ??
                ngL.ng_release_attachment_not_attached(draft.name),
          );
        }
        final path = result['path']?.toString();
        if (staged) {
          // gateway/session_images.py stages only on the session authority.
          // Legacy image.attach_bytes instead queues onto the next turn.
          if (path == null ||
              path.isEmpty ||
              result['mime'] != draft.mediaType) {
            throw const PreparedImageException();
          }
          canonicalImages.add({'path': path, 'mime': draft.mediaType});
        } else if (path != null && path.isNotEmpty) {
          queued.add(path);
        }
        draft.status = AttachmentDraftStatus.attached;
        return null;
      }
      final dataUrl = await attachmentService.readDataUrl(draft);
      final result = await gateway.call('file.attach', {
        'session_id': runtimeId,
        'name': draft.name,
        'path': '',
        'data_url': dataUrl,
      }, timeout: const Duration(minutes: 2));
      final ref = result['ref_text']?.toString() ?? '';
      if (result['attached'] != true || ref.isEmpty) {
        throw StateError(ngL.ng_release_attachment_not_attached(draft.name));
      }
      draft
        ..status = AttachmentDraftStatus.attached
        ..refText = ref;
      return ref;
    } catch (e) {
      draft
        ..status = AttachmentDraftStatus.failed
        ..error = _clean(e);
      rethrow;
    } finally {
      draft.uploadProgress = null;
      _changed();
    }
  }

  /// Puts a file too large for one WebSocket message on the gateway over
  /// HTTP in a folder of its own under the managed files' default folder,
  /// attaches it by that path, then removes the folder (unless `file.attach`
  /// used it in place, which the prompt then refers to).
  Future<String> _uploadStaged(AttachmentDraft draft) async {
    final dashboard = gateway.dashboard;
    final tooLarge = ngL.ng_attachment_too_large_for_gateway(draft.name);
    final listing = await dashboard.apiRequest('GET', 'files');
    if (listing.statusCode == 404 || listing.statusCode == 405) {
      throw StateError(tooLarge);
    }
    String home;
    try {
      home = (jsonDecode(listing.body) as Map)['path']?.toString() ?? '';
    } catch (_) {
      // Not JSON: a gateway from before the managed files.
      throw StateError(tooLarge);
    }
    if (listing.statusCode != 200 || home.isEmpty) {
      throw StateError(ngL.ng_couldn_t_upload(draft.name));
    }
    final sep = !home.contains('/') && home.contains(r'\') ? r'\' : '/';
    final random = Random.secure();
    final id = List.generate(
      16,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    final base = home.replaceFirst(_trailingPathSlashRe, '');
    final folder = '$base$sep$ngUploadsFolder$sep$id';
    final target = '$folder$sep${ngSafeUploadName(draft.name)}';
    Future<void> removeFolder() async {
      try {
        await dashboard.apiRequest(
          'DELETE',
          'files',
          body: {'path': folder, 'recursive': true},
        );
      } catch (_) {
        // Best effort: a leftover is only a file in the uploads folder.
      }
    }

    var shown = -1;
    final http.Response res;
    try {
      res = await dashboard.apiUploadStream(
        File(draft.cachedPath),
        targetPath: target,
        filename: draft.name,
        mimeType: draft.mediaType,
        onProgress: (sent, total) {
          final percent = total <= 0 ? 0 : (sent * 100 ~/ total);
          if (percent == shown) return;
          shown = percent;
          draft.uploadProgress = percent / 100;
          _changed();
        },
      );
    } catch (_) {
      await removeFolder();
      rethrow;
    }
    if (res.statusCode == 404 || res.statusCode == 405) {
      throw StateError(tooLarge);
    }
    if (res.statusCode != 200) {
      await removeFolder();
      var detail = 'HTTP ${res.statusCode}';
      try {
        detail = (jsonDecode(res.body) as Map)['detail']?.toString() ?? detail;
      } catch (_) {}
      throw StateError('${ngL.ng_couldn_t_upload(draft.name)} $detail');
    }
    var staged = target;
    try {
      final path = (jsonDecode(res.body) as Map)['path']?.toString();
      if (path != null && path.isNotEmpty) staged = path;
    } catch (_) {}
    var usedInPlace = false;
    try {
      final result = await gateway.call('file.attach', {
        'session_id': runtimeId,
        'path': staged,
        'name': draft.name,
      }, timeout: const Duration(minutes: 5));
      final uploaded = result['uploaded'];
      usedInPlace = uploaded is bool
          ? !uploaded
          : result['path']?.toString() == staged;
      final ref = result['ref_text']?.toString() ?? '';
      if (result['attached'] != true || ref.isEmpty) {
        throw StateError(ngL.ng_release_attachment_not_attached(draft.name));
      }
      return ref;
    } finally {
      if (!usedInPlace) await removeFolder();
    }
  }

  /// An image queued on a session that was then un-queued must go up again.
  void _resetQueuedImages(List<AttachmentDraft> drafts) {
    for (final draft in drafts) {
      if (draft.isImage &&
          draft.refText == null &&
          draft.status == AttachmentDraftStatus.attached) {
        draft.status = AttachmentDraftStatus.ready;
      }
    }
  }

  /// Best effort: un-queues images after a send that failed part-way.
  Future<void> _detach(List<String> paths) async {
    for (final path in paths) {
      try {
        await gateway.call('image.detach', {
          'session_id': runtimeId,
          'path': path,
        });
      } catch (_) {
        return; // the socket is likely gone, and the queue with it
      }
    }
  }

  // Freeze identification with logical intent, including an uncertain retry.
  final _mentionPrompts = <String, (String, String)>{};

  /// Sends [text] (and any [attachments]) as a new prompt. Returns whether
  /// the gateway accepted it; on failure the attachments stay with the
  /// message so Retry can send them again. A command's send/skill directive
  /// passes the gateway's [display] line: the bubble shows that, never the
  /// model-facing [text].
  Future<bool> send(
    String text, {
    List<AttachmentDraft> attachments = const [],
    String? composerImageText,
    String? submissionId,
    String? display,
    bool hidden = false,
    WorkspaceTarget? fleetTarget,
    Map<String, Object> promptParams = const {},
  }) async {
    final trimmed = text.trim();
    if (_disposed || sendOwner?.call() == false) return false;
    if (fleetTarget != null && promptParams.isNotEmpty) return false;
    // A fleet send is text only, on the exact bound route and runtime.
    if (fleetTarget != null &&
        (attachments.isNotEmpty ||
            composerImageText != null ||
            fleetTarget.route !=
                gateway.workspace.route(storedSessionId: storedId) ||
            runtimeId == null ||
            fleetTarget.runtimeSessionId != runtimeId ||
            !fleetTarget.isCurrent)) {
      return false;
    }
    if (trimmed.isEmpty && attachments.isEmpty) return false;
    // A hidden widget intent is plain text on this chat's own runtime, and
    // only starts a turn: it never steers or queues behind a running one.
    if (hidden &&
        (running ||
            attachments.isNotEmpty ||
            composerImageText != null ||
            fleetTarget != null)) {
      return false;
    }
    final shown = display?.trim() ?? '';
    if (composerImageText != null &&
        (composerImageText.trim() != trimmed || shown.isNotEmpty)) {
      return false;
    }
    if (viewingHistoryWindow) {
      await returnToLatest();
      if (_disposed) return false;
    }
    final effectiveSubmissionId = submissionId ?? const Uuid().v4();
    final NgUserItem? item = hidden
        ? null
        : NgUserItem(
            _key('u'),
            shown.isEmpty ? trimmed : shown,
            time: DateTime.now(),
            pending: true,
            attachments: List.of(attachments),
            submissionId: effectiveSubmissionId,
            composerImageText: composerImageText,
            sentText: shown.isEmpty ? null : trimmed,
            promptParams: promptParams,
          );
    if (item != null) items.add(item);
    error = null;
    running = true;
    turnStartedAt = DateTime.now();
    _changed();
    final queued = <String>[];
    PreparedImageCapture? capture;
    var mayHaveSubmitted = false;
    bool Function()? sameUploadOwner;
    try {
      if (fleetTarget == null) await _ensureSession();
      final journal =
          composerImageText != null &&
          PreparedImageStore.supports(composerImageText, attachments);
      final target = journal ? imageTarget : null;
      final live = runtimeId;
      final binding = _bindingEpoch;
      final socket = gateway.socket;
      final epoch = socket?.socketEpoch;
      sameUploadOwner = () =>
          !_disposed &&
          binding == _bindingEpoch &&
          sendOwner?.call() != false &&
          live == runtimeId &&
          identical(socket, gateway.socket) &&
          epoch == socket?.socketEpoch &&
          ConnectionMutationBarrier.isCurrent(
            gateway.connection.id,
            _imageEpoch,
          );
      void checkOwner() {
        if (!sameUploadOwner!() ||
            (journal && (target == null || imageTarget?.key != target.key))) {
          throw const PreparedImageException();
        }
      }

      checkOwner();
      // Freeze the selected transport BEFORE uploads or any paid submission.
      final retainedMention = _mentionPrompts[effectiveSubmissionId];
      if (retainedMention != null && retainedMention.$1 != trimmed) {
        throw const AgentMentionResolutionException();
      }
      var identified = retainedMention?.$2 ?? trimmed;
      if (retainedMention == null &&
          !hidden &&
          !inlineBotChild &&
          fleetTarget == null &&
          agentMentionTokens(
            trimmed,
          ).any((token) => !token.handle.contains(':')) &&
          !trimmed.startsWith('/')) {
        try {
          final roster = await gateway.call('profiles.list', const {
            'include_sessions': false,
          });
          checkOwner();
          final profiles = resolveAgentMentionProfiles(
            trimmed,
            roster,
            activeProfile: gateway.profile ?? 'default',
          );
          identified = dispatchInlineBotMentions
              ? await _inlineBots.prepare(
                  effectiveSubmissionId,
                  trimmed,
                  profiles,
                )
              : identifyAgentMentions(
                  trimmed,
                  roster,
                  activeProfile: gateway.profile,
                );
        } on NgBridgeException {
          rethrow;
        } catch (_) {
          throw const AgentMentionResolutionException();
        }
        checkOwner();
        _mentionPrompts[effectiveSubmissionId] = (trimmed, identified);
      } else if (retainedMention != null &&
          _inlineBots.shared.sharedIntent(effectiveSubmissionId)) {
        await _inlineBots.shared.requireReady([
          for (final target
              in _inlineBots.shared._intents[effectiveSubmissionId]!['targets']
                  as List)
            {'name': target},
        ]);
        checkOwner();
      }
      if (!inlineBotChild &&
          dispatchInlineBotMentions &&
          (queued.isNotEmpty || attachments.isNotEmpty)) {
        await _inlineBots.restore();
        final frozen =
            _inlineBots.shared._intents[effectiveSubmissionId]?['mode'];
        // The setting chooses transport for an identified bot request, not
        // for every source-chat attachment. An untagged image has no shared
        // intent and must not acquire a bridge prerequisite from that setting.
        // Existing shared intents (including retries) still fail closed.
        final sharedIngress = frozen == NgBotTurnMode.serverShared.name;
        if (sharedIngress) await _inlineBots.shared.requireReady(const []);
        checkOwner();
      }
      final adopted = journal
          ? await PreparedImageStore.shared.adopt(
              target!,
              composerImageText,
              attachments,
            )
          : null;
      if (journal && adopted == null) {
        capture = await PreparedImageStore.shared.capture(
          attachments,
          beforeUpload: (target: target!, text: composerImageText),
        );
      }
      checkOwner();
      final refs = <String>[];
      final wireImages = <Map<String, String>>[];
      for (final draft
          in capture?.drafts ??
              item?.attachments ??
              const <AttachmentDraft>[]) {
        if (adopted != null) break;
        checkOwner();
        final ref =
            draft.refText ??
            await _upload(draft, queued, wireImages, checkOwner);
        if (ref != null) refs.add(ref);
      }
      // Identification/mode WAL and shared readiness precede every attachment upload.
      // Like Desktop and Kyllene: the file references first, then the text.
      final prompt =
          adopted?.entry.prompt ??
          [
            refs.join('\n'),
            identified,
          ].where((part) => part.trim().isNotEmpty).join('\n\n');
      checkOwner();
      final attempt =
          adopted ??
          (journal
              ? await PreparedImageStore.shared.prepare(
                  target!,
                  composerImageText,
                  capture!,
                  prompt: prompt,
                  wireImages: wireImages,
                  copyOnly: !gateway.sessionAuthority,
                )
              : null);
      checkOwner();
      if (attempt != null && item != null) {
        item.submissionId = attempt.id;
        item.recoverInComposer = true;
      }
      final wireSubmissionId = item?.submissionId ?? effectiveSubmissionId;
      final explicitImages = adopted?.entry.wireImages ?? wireImages;
      checkOwner();
      await _inlineBots.shared.bindSubmission(
        effectiveSubmissionId,
        wireSubmissionId,
        adopted: adopted != null,
      );
      checkOwner();
      _clearRetainedModelMutation();
      _retainedUndoMutation = null;
      mayHaveSubmitted = true;
      final result = fleetTarget != null
          ? await fleetTarget.submitFleetText(prompt, wireSubmissionId)
          : await _submitPromptWithCompatibility(
              {
                ...promptParams,
                'session_id': runtimeId,
                'text': prompt,
                if (explicitImages.isNotEmpty) 'attachments': explicitImages,
              },
              submissionId: wireSubmissionId,
              attempt: attempt,
              checkOwner: checkOwner,
            );
      if (attempt != null) await attempt.receipt(result, live!);
      item?.pending = false;
      // A canonical receipt names the execution its admission started.
      _adoptExecutionGeneration(result['execution_generation']);
      final status = result['status']?.toString();
      if (item != null && status == 'queued' && item.sentText == null) {
        item.text = trimmed;
      }
      _changed();
      if (item != null && item.attachments.isNotEmpty) {
        unawaited(attachmentService.removeAll(item.attachments));
      }
      if (!inlineBotChild && sameUploadOwner()) {
        try {
          await _inlineBots.launch(effectiveSubmissionId);
        } catch (_) {
          // Child orchestration cannot revoke the source admission ACK.
          _inlineBots.parentFailed(effectiveSubmissionId);
        }
      }
      return true;
    } catch (e) {
      if (!inlineBotChild) _inlineBots.parentFailed(effectiveSubmissionId);
      if (item != null) {
        if (!mayHaveSubmitted && sameUploadOwner?.call() == true) {
          await _detach(queued);
          _resetQueuedImages(item.attachments);
        }
        if (item.recoverInComposer) {
          await attachmentService.removeAll(item.attachments);
        }
        item.pending = false;
        item.failure = _clean(e);
      } else {
        error = _clean(e);
      }
      running = false;
      turnStartedAt = null;
      _changed();
      return false;
    } finally {
      await capture?.close();
    }
  }

  /// Steers the running turn at its next safe boundary. On the canonical
  /// session authority the guidance names the exact execution the user saw
  /// ([_executionGeneration] now); a turn that changed meanwhile refuses it
  /// (`stale_generation`). Never sent again: it has no idempotency key, and
  /// a newer turn must not get guidance meant for another.
  Future<void> steer(String text) async {
    final trimmed = text.trim();
    final id = runtimeId;
    if (trimmed.isEmpty || id == null) return;
    final canonical = gateway.sessionAuthority;
    final generation = _executionGeneration;
    final item = NgUserItem(
      _key('u'),
      trimmed,
      time: DateTime.now(),
      steered: true,
      pending: true,
    );
    items.add(item);
    _changed();
    if (canonical && generation == null) {
      item.pending = false;
      item.failure = ngL.ng_turn_not_known_yet;
      _changed();
      return;
    }
    try {
      final ack = await gateway.call('session.steer', {
        'session_id': id,
        if (canonical) 'execution_generation': generation,
        'text': trimmed,
      });
      item.pending = false;
      // Only `queued` is delivery; `rejected` (or anything unknown) is not,
      // and is not sent again either.
      if (ack['status'] != 'queued' && ack['voice_stopped'] != true) {
        item.failure = ngL.ng_steer_rejected;
      }
    } catch (e) {
      item.pending = false;
      item.failure = _controlFailure(e);
    }
    _changed();
  }

  /// A refused Stop/Steer, as the person reads it.
  static String _controlFailure(Object e) =>
      e is JsonRpcError && e.reason == 'stale_generation'
      ? ngL.ng_turn_changed
      : _clean(e);

  /// Queues [text] (and any [attachments]) to send once the running turn ends.
  ///
  /// Queueing is fresh intent, so a park from Stop or a failed turn is lifted.
  /// The entry still waits while a turn is running.
  void enqueue(
    String text, {
    List<AttachmentDraft> attachments = const [],
    String? composerImageText,
  }) {
    final trimmed = text.trim();
    if ((trimmed.isEmpty && attachments.isEmpty) || !draftOwnerCurrent) return;
    queued.add(
      NgQueued(
        _key('q'),
        trimmed,
        attachments: List.unmodifiable(attachments),
        composerImageText: composerImageText,
      ),
    );
    localQueuePaused = false;
    _changed();
    _scheduleLocalDrain();
  }

  void unqueue(NgQueued item) {
    final removed = queued.remove(item);
    if (removed && item.attachments.isNotEmpty) {
      unawaited(attachmentService.removeAll(item.attachments));
    }
    if (queued.isEmpty) localQueuePaused = false;
    _changed();
  }

  /// Row send. While a turn is running this unparks, moves [item] to the
  /// head and interrupts; the settle drain admits it. While idle it admits
  /// [item] now and leaves the rest to follow.
  Future<void> sendQueuedNow(NgQueued item) async {
    final index = queued.indexOf(item);
    if (!draftOwnerCurrent || index < 0 || item.key == editingLocalKey) {
      return;
    }
    if (index > 0) {
      queued.removeAt(index);
      queued.insert(0, item);
    }
    localQueuePaused = false;
    _changed();
    if (running) {
      await stop(parkLocalQueue: false);
      return;
    }
    if (queued.isEmpty || !identical(queued.first, item)) return;
    queued.removeAt(0);
    if (queued.isEmpty) localQueuePaused = false;
    await send(
      item.text,
      display: item.display,
      attachments: item.attachments,
      composerImageText: item.composerImageText,
    );
  }

  /// Stops the running turn. On the canonical session authority the stop
  /// names the exact execution the user saw ([_executionGeneration] now): a
  /// later claim is never stopped by it, and `stale_generation` is reported,
  /// not retried against the newer turn. Legacy gateways get their own shape.
  Future<void> stop({bool parkLocalQueue = true}) async {
    if (parkLocalQueue && queued.isNotEmpty) setLocalQueuePaused(true);
    final id = runtimeId;
    if (id == null) return;
    final canonical = gateway.sessionAuthority;
    final generation = _executionGeneration;
    final identity = sendOwnerIdentity?.call();
    bool mayStop() =>
        sendOwnerIdentity == null ||
        (_answerOwnerCurrent &&
            identical(identity, sendOwnerIdentity?.call()) &&
            runtimeId == id &&
            _executionGeneration == generation);
    if (!mayStop()) return;
    if (canonical && generation == null) {
      error = ngL.ng_couldn_t_stop(ngL.ng_turn_not_known_yet);
      _changed();
      return;
    }
    try {
      final holdQueue = canonical && parkLocalQueue && ownerSupportsQueueHold;
      await gateway.callGuarded('session.interrupt', {
        'session_id': id,
        if (canonical) 'execution_generation': generation,
        if (holdQueue) 'hold_queue': true,
      }, maySend: mayStop);
    } catch (e) {
      error = ngL.ng_couldn_t_stop(_controlFailure(e));
      _changed();
    }
  }

  /// Releases queued input held on the session owner after a Stop
  /// (`prompt.resume_queue`, `canonical_sessions.py:399-401`).
  ///
  /// On a refusal the held state stays true so the Resume button remains
  /// available to retry (`discard-lost-prompt.ts:33-34`). On `-32601` (older
  /// gateway) hides the control quietly with no error noise.
  Future<bool> resumeHeldQueue() async {
    final id = runtimeId ?? storedId;
    if (_disposed || resumingHeldQueue || id == null) return false;
    resumingHeldQueue = true;
    error = null;
    _changedNow();
    try {
      final handle = await gateway.call('prompt.resume_queue', {
        'session_id': id,
      });
      if (_disposed) return false;
      _withAuthority(handle);
      serverQueueHeld = false;
      return true;
    } on JsonRpcError catch (e) {
      if (_disposed) return false;
      if (ngIsMethodNotFound(e)) {
        ownerSupportsQueueHold = false;
        serverQueueHeld = false;
        return false;
      }
      error = _controlFailure(e);
      return false;
    } catch (e) {
      if (_disposed) return false;
      error = _clean(e);
      return false;
    } finally {
      if (!_disposed) {
        resumingHeldQueue = false;
        _changedNow();
      }
    }
  }

  static const _compactionMarkers = [
    '[CONTEXT COMPACTION',
    '[CONTEXT SUMMARY]:',
    '[END OF PRIOR CONTEXT',
  ];

  static bool _isHumanUserTurn(Map<dynamic, dynamic> row) {
    if (row['role'] != 'user') return false;
    final displayKind = row['display_kind']?.toString() ?? '';
    if (displayKind.isNotEmpty && displayKind != 'steer') return false;
    final rowId = _authorityInt(row['row_id'] ?? row['id']);
    if (rowId == null || rowId <= 0) return false;
    if (row['archived'] == true) return false;
    final content = row['content'];
    if (content is String &&
        _compactionMarkers.any((marker) => content.contains(marker))) {
      return false;
    }
    return true;
  }

  static String _extractUndoText(Object? content) {
    if (content is String) return content;
    if (content is List) {
      final buf = StringBuffer();
      for (final part in content) {
        if (part is String) {
          buf.write(part);
        } else if (part is Map) {
          final type = part['type']?.toString();
          final text = part['text'];
          if ((type == 'text' ||
                  type == 'input_text' ||
                  type == 'output_text') &&
              text is String) {
            buf.write(text);
          }
        }
      }
      return buf.toString();
    }
    return '';
  }

  /// Drops the last [turnsBack] user turn(s) and everything after them.
  ///
  /// - On a canonical session authority (`gateway.sessionAuthority == true`),
  ///   mirrors Desktop's `/undo` (`slash-session-commands.ts`): reads the
  ///   authoritative snapshot (`session.resume`), derives the target durable
  ///   `row_id`, and sends a revision- and generation-fenced `session.mutate`
  ///   (`operation: 'rewind'`), retaining the derived request across lost
  ///   replies.
  /// - On a legacy gateway, sends `session.undo` (`contracts/sessions.py:450`)
  ///   and hides cleanly on `-32601`.
  Future<NgUndoOutcome> undoLastTurn({int turnsBack = 1}) async {
    if (turnsBack < 1) {
      return NgUndoOutcome(
        NgUndoStatus.failed,
        message: ngL.ng_h1se_undo_usage,
      );
    }
    if (_disposed || undoing) {
      return const NgUndoOutcome(NgUndoStatus.nothing);
    }
    if (running) {
      return NgUndoOutcome(
        NgUndoStatus.busy,
        message: ngL.ng_h1se_undo_busy_running,
      );
    }
    undoing = true;
    error = null;
    _changedNow();
    try {
      if (gateway.sessionAuthority) {
        return await _undoCanonical(turnsBack: turnsBack);
      }
      return await _undoLegacy();
    } finally {
      if (!_disposed) {
        undoing = false;
        _changedNow();
      }
    }
  }

  Future<NgUndoOutcome> _undoCanonical({required int turnsBack}) async {
    final id = storedId ?? runtimeId;
    if (id == null) return const NgUndoOutcome(NgUndoStatus.nothing);

    Map<String, dynamic> params;
    String fallbackText = '';
    final retained = _retainedUndoMutation;
    if (retained != null && retained['session_id'] == id) {
      // Replay the retained derived rewind verbatim after a lost reply so we
      // never derive and undo a second turn.
      params = retained;
    } else {
      final snapshot = await gateway.call('session.resume', {'session_id': id});
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      _withAuthority(snapshot);
      runtimeId = snapshot['session_id']?.toString() ?? runtimeId;
      final rawMessages = snapshot['messages'];
      final turns = <Map<dynamic, dynamic>>[
        if (rawMessages is List)
          for (final row in rawMessages)
            if (row is Map && _isHumanUserTurn(row)) row,
      ];
      if (turns.length < turnsBack) {
        return const NgUndoOutcome(NgUndoStatus.nothing);
      }
      final target = turns[turns.length - turnsBack];
      final targetRowId = _authorityInt(target['row_id'] ?? target['id']);
      if (targetRowId == null || targetRowId <= 0) {
        return const NgUndoOutcome(NgUndoStatus.nothing);
      }
      fallbackText = _extractUndoText(target['content']).trim();
      final rev = _revision;
      final gen = _executionGeneration;
      if (rev == null || gen == null) {
        return NgUndoOutcome(
          NgUndoStatus.failed,
          message: rev == null
              ? ngL.ng_wire_revision_unavailable
              : ngL.ng_wire_generation_unavailable,
        );
      }
      params = <String, dynamic>{
        'session_id': id,
        'request_id': const Uuid().v4(),
        'expected_revision': rev,
        'expected_generation': gen,
        'operation': 'rewind',
        'payload': <String, dynamic>{'target_message_id': targetRowId},
      };
      _retainedUndoMutation = params;
    }

    try {
      final receipt = await gateway.call('session.mutate', params);
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      _retainedUndoMutation = null;
      _withAuthority(receipt);
      final removed =
          _authorityInt(receipt['rewound_count'] ?? receipt['removed']) ?? 0;
      if (receipt['status'] == 'nothing' || removed <= 0) {
        return const NgUndoOutcome(NgUndoStatus.nothing);
      }
      final targetMsg = receipt['target_message'];
      final receiptText = targetMsg is Map
          ? _extractUndoText(targetMsg['content']).trim()
          : '';
      final prefill = receiptText.isNotEmpty ? receiptText : fallbackText;

      _dropLocalTrailingUserTurns(turnsBack);
      await _reloadShownHistory();

      String? rollbackHint;
      final timestamp = targetMsg is Map ? targetMsg['timestamp'] : null;
      final targetId = targetMsg is Map ? targetMsg['id'] : null;
      if (timestamp is num && !_disposed) {
        try {
          final listed = await gateway.call('rollback.list', {
            'session_id': id,
            'undo_since': timestamp,
            if (targetId is int) 'undo_message_id': targetId,
          });
          final hint = listed['undo_hint'];
          if (hint is Map && hint['text'] is String) {
            final text = (hint['text'] as String).trim();
            if (text.isNotEmpty) rollbackHint = text;
          }
        } catch (_) {
          // Advisory only: older owners refuse `undo_since`.
        }
      }
      return NgUndoOutcome(
        NgUndoStatus.undone,
        removed: removed,
        prefillText: prefill.isEmpty ? null : prefill,
        rollbackHint: rollbackHint,
      );
    } on JsonRpcError catch (e) {
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      if (ngIsMethodNotFound(e)) {
        _retainedUndoMutation = null;
        undoUnsupported = true;
        return const NgUndoOutcome(NgUndoStatus.unsupported);
      }
      final reason = e.reason ?? e.data['reason']?.toString();
      if (reason != null && reason.isNotEmpty) {
        // Any typed refusal wrote nothing: forget the retained rewind and adopt
        // any fresh fences the owner named.
        _retainedUndoMutation = null;
        _withAuthority(e.data);
      }
      if (reason == 'session_busy') {
        final compressing = e.data['field'] == 'compression';
        return NgUndoOutcome(
          NgUndoStatus.busy,
          message: compressing
              ? ngL.ng_h1se_undo_busy_compressing
              : ngL.ng_h1se_undo_busy_running,
        );
      }
      return NgUndoOutcome(NgUndoStatus.failed, message: _clean(e));
    } catch (e) {
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      // Ambiguous transport failure: keep `_retainedUndoMutation` so a retry
      // replays the same `request_id`.
      return NgUndoOutcome(NgUndoStatus.failed, message: _clean(e));
    }
  }

  Future<NgUndoOutcome> _undoLegacy() async {
    final String runtime;
    try {
      runtime = await _ensureCommandSession();
    } catch (e) {
      return NgUndoOutcome(NgUndoStatus.failed, message: _clean(e));
    }
    if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
    final lastUser = items.whereType<NgUserItem>().lastOrNull;
    final lastText = (lastUser?.sentText ?? lastUser?.text ?? '').trim();
    try {
      // `SessionUndoParams` / `SessionUndoResult` (`contracts/sessions.py:450-462`).
      final result = await gateway.call('session.undo', {
        'session_id': runtime,
        'intent': 'undo',
      });
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      final removed = _authorityInt(result['removed']) ?? 0;
      if (removed <= 0) {
        return const NgUndoOutcome(NgUndoStatus.nothing);
      }
      String? rollbackHint;
      final hint = result['undo_hint'];
      if (hint is Map && hint['text'] is String) {
        final text = (hint['text'] as String).trim();
        if (text.isNotEmpty) rollbackHint = text;
      }
      _dropLocalTrailingUserTurns(1);
      await _reloadShownHistory();
      return NgUndoOutcome(
        NgUndoStatus.undone,
        removed: removed,
        prefillText: lastText.isEmpty ? null : lastText,
        rollbackHint: rollbackHint,
      );
    } on JsonRpcError catch (e) {
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      if (ngIsMethodNotFound(e)) {
        undoUnsupported = true;
        return const NgUndoOutcome(NgUndoStatus.unsupported);
      }
      if (e.code == 4009) {
        return NgUndoOutcome(
          NgUndoStatus.busy,
          message: e.message.trim().isNotEmpty
              ? e.message.trim()
              : ngL.ng_h1se_undo_busy_running,
        );
      }
      return NgUndoOutcome(NgUndoStatus.failed, message: _clean(e));
    } catch (e) {
      if (_disposed) return const NgUndoOutcome(NgUndoStatus.nothing);
      return NgUndoOutcome(NgUndoStatus.failed, message: _clean(e));
    }
  }

  void _dropLocalTrailingUserTurns(int turnsBack) {
    var remaining = turnsBack;
    for (var i = items.length - 1; i >= 0; i--) {
      if (items[i] is NgUserItem) {
        remaining--;
        if (remaining == 0) {
          items.removeRange(i, items.length);
          _changedNow();
          return;
        }
      }
    }
  }

  /// Stops the running turn, then sends [text] (and any [attachments]).
  Future<void> stopAndSend(
    String text, {
    List<AttachmentDraft> attachments = const [],
    String? composerImageText,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty) return;
    queued.insert(
      0,
      NgQueued(
        _key('q'),
        trimmed,
        attachments: List.unmodifiable(attachments),
        composerImageText: composerImageText,
      ),
    );
    localQueuePaused = false;
    await stop(parkLocalQueue: false);
  }

  // ── Slash commands (Kyllene's ChatSession.runCommand) ─────────────────

  /// Side answers already shown (a replayed event is not a second answer).
  final Set<String> _sideAnswers = {};

  /// Runs `/btw`, `/background` (`/bg`) or `/handoff` through its own RPC,
  /// the way Desktop does, under a command card: never through
  /// `slash.exec` (whose capture window closes before the answer) and never
  /// as a prompt. A new chat is created and a stored chat attached first,
  /// as Desktop's `ensureSessionId` does, so the RPC never names a stale id.
  /// Returns null when [command] is not one of these, or the gateway has no
  /// such method: the ordinary command path then runs it.
  Future<NgDedicatedResult?> runDedicated(NgSlashLine command) async {
    final kind = dedicatedSlash(command.name);
    if (kind == null || kind == DedicatedSlash.resume) return null;
    final card = NgCommandItem(_key('c'), command.label, time: DateTime.now());
    items.add(card);
    error = null;
    _changedNow();
    final usage = planDedicated(
      name: command.name,
      arg: command.arg,
      sessionId: 'unused',
      l10n: ngL,
    );
    if (usage.request == null) {
      card
        ..output = usage.notice ?? ''
        ..running = false;
      _changedNow();
      return NgDedicatedResult(card);
    }
    final String runtime;
    try {
      runtime = await _ensureCommandSession();
    } catch (e) {
      _commandFailed(
        card,
        NgCommandResult.failed,
        ngL.ng_slash_command_failed(_clean(e)),
      );
      return NgDedicatedResult(card);
    }
    if (_disposed) return NgDedicatedResult(card);
    final run = await runDedicatedCommand(
      name: command.name,
      arg: command.arg,
      sessionId: runtime,
      l10n: ngL,
      rpc: (method, params) =>
          gateway.call(method, params, timeout: kNgSlashCommandTimeout),
    );
    final answer = run?.answer;
    if (answer == null || answer.fallbackToExec) {
      items.remove(card);
      _changedNow();
      return null;
    }
    if (answer.failed) {
      _commandFailed(
        card,
        NgCommandResult.failed,
        ngL.ng_slash_command_failed(answer.notice),
      );
      return NgDedicatedResult(card);
    }
    card
      ..output = answer.notice
      ..running = false;
    _changedNow();
    return NgDedicatedResult(
      card,
      handoffSession: answer.watchHandoff ? runtime : null,
    );
  }

  /// Shows how a watched handoff ended on its command card.
  void settleHandoff(NgCommandItem card, String text, {bool failed = false}) {
    if (_disposed) return;
    if (!items.contains(card)) items.add(card);
    card
      ..output = card.output.isEmpty ? text : '${card.output}\n$text'
      ..running = false
      ..failed = failed;
    _changedNow();
  }

  /// Whether this connection said it has no `slash.exec` (an older gateway).
  bool get slashExecUnsupported =>
      ngSlashExecUnsupported(gateway.socket ?? gateway);

  /// Runs [command] on the gateway the way Kyllene and Classic do, under a
  /// card in the transcript: `slash.exec` first, then `command.dispatch`
  /// (the gateway's stage for skills, bundles and quick commands) only after
  /// a definite refusal. A lost reply (timeout, dropped socket) never falls
  /// back or resends: both methods reach the same executor and the first may
  /// already have run. A send/skill directive becomes a prompt through
  /// [send] (queued while a turn runs), showing the gateway's `display`.
  Future<NgCommandOutcome> runCommand(NgSlashLine command) async {
    if (command.name == 'discard' && gateway.sessionAuthority) {
      return _discardLostTurns(command);
    }
    if (slashExecUnsupported) {
      return const NgCommandOutcome(NgCommandResult.unsupported);
    }
    final card = NgCommandItem(_key('c'), command.label, time: DateTime.now());
    items.add(card);
    error = null;
    _changedNow();
    final String runtime;
    try {
      runtime = await _ensureCommandSession();
    } catch (e) {
      return _commandFailed(
        card,
        NgCommandResult.failed,
        ngL.ng_slash_command_failed(_clean(e)),
      );
    }
    return _execute(card, command, runtime, followAlias: true);
  }

  /// Acknowledges turns recovered as `unknown` after the owner restarted.
  /// Desktop's Discard action uses this same fenced RPC: the lost prompt is
  /// never replayed, and resolving the head lets its saved followers run.
  /// A bare command resolves every currently lost turn in this chat; an
  /// optional argument names exactly one admission. The row's own generation
  /// is mandatory—using the chat's current generation could discard new work.
  Future<NgCommandOutcome> _discardLostTurns(NgSlashLine command) async {
    final card = NgCommandItem(_key('c'), command.label, time: DateTime.now());
    items.add(card);
    error = null;
    _changedNow();

    final id = storedId ?? runtimeId;
    if (id != null) {
      try {
        // Re-read immediately before acting: another surface may already have
        // resolved the row, or recovery may have published a new unknown one.
        final snapshot = await gateway.call('session.resume', {
          'session_id': id,
        });
        if (_disposed) {
          return NgCommandOutcome(NgCommandResult.done, item: card);
        }
        _withAuthority(snapshot);
        runtimeId = snapshot['session_id']?.toString() ?? runtimeId;
      } catch (e) {
        return _commandFailed(
          card,
          NgCommandResult.failed,
          ngL.ng_slash_command_failed(_clean(e)),
        );
      }
    }

    final requested = command.arg.trim();
    final lost = [
      for (final entry in _unknownAdmissions.entries)
        if (requested.isEmpty || entry.key == requested) entry,
    ];
    if (lost.isEmpty) {
      card
        ..output = ngL.ng_slash_discard_nothing
        ..running = false;
      _changedNow();
      return NgCommandOutcome(NgCommandResult.done, item: card);
    }

    var resolved = 0;
    for (final admission in lost) {
      try {
        final receipt = await gateway.call('prompt.resolve_unknown', {
          'session_id': runtimeId ?? id,
          'admission_id': admission.key,
          'execution_generation': admission.value,
        }, timeout: kNgSlashCommandTimeout);
        if (_disposed) {
          return NgCommandOutcome(NgCommandResult.done, item: card);
        }
        _unknownAdmissions.remove(admission.key);
        _withAuthority(receipt);
        resolved++;
      } catch (e) {
        final deliveryUnknown = e is JsonRpcError && isSlashDeliveryUnknown(e);
        return _commandFailed(
          card,
          deliveryUnknown
              ? NgCommandResult.deliveryUnknown
              : NgCommandResult.failed,
          deliveryUnknown
              ? ngL.ng_slash_command_delivery_unknown
              : ngL.ng_slash_command_failed(_clean(e)),
        );
      }
    }
    card
      ..output = ngL.ng_slash_discard_done(resolved)
      ..running = false;
    _changedNow();
    return NgCommandOutcome(NgCommandResult.done, item: card);
  }

  /// The live runtime id for a session-scoped call (completions, Compress,
  /// the context breakdown). A stored chat that is not attached yet attaches
  /// first: a stored id is never sent where a runtime id belongs. A new chat
  /// is created only when [create] (Desktop's `ensureSessionId`); otherwise
  /// it has no session yet and the answer is null.
  Future<String?> liveSessionId({bool create = false}) async {
    final live = runtimeId;
    if (live != null) return live;
    if (storedId == null && !create) return null;
    try {
      return await _ensureCommandSession();
    } catch (_) {
      return null;
    }
  }

  /// The live session a command runs in: a new chat is created as a prompt
  /// would create it; a stored chat that is not attached yet attaches
  /// rather than starting another session.
  Future<String> _ensureCommandSession() async {
    if (storedId == null) {
      await _ensureSession();
    } else if (runtimeId == null) {
      await _attach();
    }
    final id = runtimeId;
    if (id == null) throw StateError(error ?? ngL.ng_offline);
    return id;
  }

  Future<NgCommandOutcome> _execute(
    NgCommandItem card,
    NgSlashLine command,
    String runtime, {
    required bool followAlias,
  }) async {
    final connection = gateway.socket ?? gateway;
    Map<String, dynamic> reply;
    try {
      reply = await gateway.call('slash.exec', {
        'session_id': runtime,
        'command': command.line,
      }, timeout: kNgSlashCommandTimeout);
    } on JsonRpcError catch (e) {
      if (ngIsMethodNotFound(e)) {
        // Nothing ran: the line goes out as a prompt, as it always did here.
        ngMarkSlashExecUnsupported(connection);
        items.remove(card);
        _changedNow();
        return const NgCommandOutcome(NgCommandResult.unsupported);
      }
      if (isSlashDeliveryUnknown(e)) {
        return _commandFailed(
          card,
          NgCommandResult.deliveryUnknown,
          ngL.ng_slash_command_delivery_unknown,
        );
      }
      if (!isSlashCommandRefusal(e) && !ngIsDispatchRedirect(e)) {
        return _commandFailed(card, NgCommandResult.failed, _rpcFailure(e));
      }
      // A definite refusal: nothing ran, so the dispatch stage may try.
      try {
        reply = await gateway.call('command.dispatch', {
          'session_id': runtime,
          'name': command.name,
          if (command.arg.isNotEmpty) 'arg': command.arg,
        }, timeout: kNgSlashCommandTimeout);
      } on JsonRpcError catch (d) {
        if (isSlashDeliveryUnknown(d)) {
          return _commandFailed(
            card,
            NgCommandResult.deliveryUnknown,
            ngL.ng_slash_command_delivery_unknown,
          );
        }
        if (ngIsMethodNotFound(d) ||
            isSlashCommandRefusal(d) ||
            ngIsNotDispatchable(d)) {
          return _commandFailed(
            card,
            NgCommandResult.refused,
            _refusalText(e) ?? _refusalText(d) ?? ngL.ng_slash_command_refused,
          );
        }
        return _commandFailed(card, NgCommandResult.failed, _rpcFailure(d));
      } catch (d) {
        return _commandFailed(
          card,
          NgCommandResult.failed,
          ngL.ng_slash_command_failed(_clean(d)),
        );
      }
    } catch (e) {
      return _commandFailed(
        card,
        NgCommandResult.failed,
        ngL.ng_slash_command_failed(_clean(e)),
      );
    }
    final result = SlashCommandResult.fromResult(reply);
    if (followAlias && result.aliasTarget.isNotEmpty) {
      // Once: an alias naming another alias shows what the gateway said.
      final next = command.aliasedTo(result.aliasTarget);
      if (next != null) {
        return _execute(card, next, runtime, followAlias: false);
      }
    }
    if (result.isPrompt) {
      _settleCommandCard(card, result.notice);
      final display = result.display.isNotEmpty
          ? result.display
          : command.label;
      if (running) {
        // Like any message sent mid-turn: it waits for the turn to end.
        queued.add(NgQueued(_key('q'), result.text, display: display));
        _changedNow();
      } else {
        await send(result.text, display: display);
      }
      return NgCommandOutcome(NgCommandResult.sentAsPrompt, item: card);
    }
    if (result.isPrefill) {
      _settleCommandCard(card, result.notice, keep: true);
      // `/undo` took turns off the stored transcript: show it without them.
      await _reloadShownHistory();
      return NgCommandOutcome(
        NgCommandResult.prefill,
        text: result.text,
        item: card,
      );
    }
    card
      ..output = result.text.trim().isEmpty
          ? ngL.ng_slash_command_done
          : ngStripAnsi(result.text).trimRight()
      ..running = false;
    _changedNow();
    return NgCommandOutcome(NgCommandResult.done, item: card);
  }

  NgCommandOutcome _commandFailed(
    NgCommandItem card,
    NgCommandResult result,
    String message,
  ) {
    if (!items.contains(card)) items.add(card);
    card
      ..output = message
      ..running = false
      ..failed = true;
    _changedNow();
    return NgCommandOutcome(result, item: card);
  }

  /// Shows [notice] on the card, or drops the card when there is nothing to
  /// show (and [keep] is false).
  void _settleCommandCard(
    NgCommandItem card,
    String notice, {
    bool keep = false,
  }) {
    card.running = false;
    if (notice.trim().isNotEmpty) {
      card.output = ngStripAnsi(notice).trim();
    } else if (!keep) {
      items.remove(card);
    }
    _changedNow();
  }

  /// Puts [text] on [card] (a prefill the composer could not take because
  /// the user typed meanwhile), or drops a card with nothing to show.
  void settleCommand(NgCommandItem card, {String? text}) {
    final add = text?.trim() ?? '';
    if (add.isNotEmpty) {
      if (!items.contains(card)) items.add(card);
      card.output = card.output.isEmpty ? add : '${card.output}\n\n$add';
    } else if (card.output.isEmpty) {
      items.remove(card);
    }
    card.running = false;
    _changedNow();
  }

  static String? _refusalText(JsonRpcError error) {
    final detail = error.data['detail'];
    return detail is String && detail.trim().isNotEmpty ? detail.trim() : null;
  }

  static String _rpcFailure(JsonRpcError error) {
    final detail = _refusalText(error);
    final message = error.message.trim();
    return ngL.ng_slash_command_failed(
      detail ?? (message.isEmpty ? error.method : message),
    );
  }

  /// Reads the shown window of the stored transcript again (after `/undo`
  /// and the like), keeping the command cards since the last turn.
  Future<void> _reloadShownHistory() async {
    final id = storedId;
    if (id == null || running || _disposed) return;
    try {
      final limit = max(ngHistoryPage, _rowIds.length).clamp(1, 500);
      final rows = await _fetchRows(id, limit: limit);
      if (_disposed || storedId != id || running) return;
      final tail = <NgCommandItem>[];
      for (var i = items.length - 1; i >= 0 && items[i] is NgCommandItem; i--) {
        tail.insert(0, items[i] as NgCommandItem);
      }
      _setRows(rows, limit);
      items.addAll(tail);
      _changedNow();
    } catch (_) {
      // The transcript stays as shown; the next catch-up reads it again.
    }
  }

  Future<Map<String, dynamic>> _submitPromptWithCompatibility(
    Map<String, dynamic> baseParams, {
    required String submissionId,
    PreparedImageAttempt? attempt,
    required void Function() checkOwner,
  }) async {
    final sent = <String, dynamic>{
      ...baseParams,
      'submission_id': submissionId,
    };
    Future<Map<String, dynamic>> submit(Map<String, dynamic> params) {
      if (!inlineBotChild) {
        return gateway.call(
          'prompt.submit',
          params,
          timeout: const Duration(seconds: 60),
        );
      }
      return gateway.callGuarded(
        'prompt.submit',
        params,
        timeout: const Duration(seconds: 60),
        maySend: () {
          try {
            checkOwner();
            return true;
          } catch (_) {
            return false;
          }
        },
      );
    }

    try {
      return await submit(sent);
    } on JsonRpcError catch (e) {
      // Backends predating confirm_deep_truncate reject it at contract
      // admission (4000, handler never runs). The user already confirmed, so
      // retry once without only that field — mirror of Desktop's
      // runRewindSubmit (rewind.ts).
      if (isRejectedDeepTruncatePayload(
        code: e.code,
        message: e.message,
        sentParams: sent,
      )) {
        return submit(stripRejectedDeepTruncate(sent));
      }
      if (!isRejectedSubmissionIdError(e)) rethrow;
      if (attempt != null) await attempt.beforeLegacy();
      checkOwner();
      return submit(baseParams);
    }
  }

  /// Retry for the last prompt, the way Desktop retries.
  ///
  /// A submission the gateway never accepted goes again with the SAME
  /// `submission_id`, so a gateway that did receive it answers with the turn
  /// it already has. A turn the gateway accepted is regenerated (Desktop's
  /// `runReload`): the running turn is interrupted first, then the prompt is
  /// submitted with `confirm_truncate` and its durable row
  /// (`truncate_before_row_id`), replacing the failed turn. Without a
  /// durable row nothing is sent: a plain resubmit would append the same
  /// turn twice.
  Future<NgRetryResult> retryLast() async {
    final last = items
        .whereType<NgUserItem>()
        .where((item) => !item.steered)
        .lastOrNull;
    if (last == null) return NgRetryResult.nothing;
    if (last.failure != null) {
      if (last.recoverInComposer) return NgRetryResult.nothing;
      items.remove(last);
      final sent = await send(
        last.sentText ?? last.text,
        attachments: last.attachments,
        composerImageText: last.composerImageText,
        submissionId: last.submissionId,
        display: last.sentText == null ? null : last.text,
        promptParams: last.promptParams,
      );
      return sent ? NgRetryResult.resent : NgRetryResult.failed;
    }
    final text = last.sentText ?? last.text;
    final String runtime;
    try {
      runtime = await _ensureCommandSession();
    } catch (_) {
      return NgRetryResult.notFound;
    }
    if (running) {
      await stop(parkLocalQueue: false);
      for (var i = 0; i < 50 && running && !_disposed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (_disposed || running) return NgRetryResult.failed;
    }
    final target = await resolveRegenerateTarget(
      rpc: (method, params) => gateway.call(method, params),
      sessionId: runtime,
      text: text,
    );
    if (_disposed) return NgRetryResult.nothing;
    if (target == null) return NgRetryResult.notFound;
    final index = items.indexOf(last);
    if (index < 0) return NgRetryResult.nothing;
    // As Desktop's applyReloadOptimistic: the replaced turn leaves the view.
    final replaced = items.sublist(index);
    items.removeRange(index, items.length);
    final sent = await send(
      text,
      display: last.sentText == null ? null : last.text,
      // runRewindSubmit's params for the resolved row (Desktop's runReload).
      promptParams: regenerateSubmitParams(target.rowId),
    );
    if (!sent && !_disposed) {
      // Desktop's rollback: the transcript as it was, and why.
      final failed = items.whereType<NgUserItem>().lastOrNull;
      if (failed != null && failed.failure != null) {
        error = failed.failure;
        items.remove(failed);
      }
      items.addAll(replaced);
      _changedNow();
    }
    return sent ? NgRetryResult.regenerated : NgRetryResult.failed;
  }

  /// Where an edit or restore of [item] cuts, from the session's full saved
  /// transcript (`session.history`): the durable row (the bubble's own row
  /// id first, as Desktop's `source.rowId`) and whether later user turns are
  /// archived. The items on screen are a paged window and cannot answer
  /// either. Null when the saved transcript does not hold the turn yet:
  /// a cut would be a guess, so nothing may be sent.
  Future<NgRewindTarget?> rewindTargetFor(NgUserItem item) async {
    final users = items
        .whereType<NgUserItem>()
        .where((entry) => !entry.steered)
        .toList();
    final index = users.indexOf(item);
    final ordinal = index < 0 ? users.length : index;
    final shownLater = index >= 0 && index < users.length - 1;
    final String runtime;
    try {
      runtime = await _ensureCommandSession();
    } catch (_) {
      return null;
    }
    final history = await RewindHistory.read(
      (method, params) => gateway.call(method, params),
      runtime,
    );
    if (_disposed) return null;
    if (history == null) {
      // The transcript cannot be read (an old gateway): the bubble's own
      // row, or Desktop's plain resubmit.
      return (
        rowId: item.rowId,
        laterTurns: shownLater,
        ordinal: ordinal,
        maxRowId: null,
      );
    }
    final rowId = history.rowFor(
      bubbleRowId: item.rowId,
      sourceText: item.text,
      expectedOrdinal: ordinal,
    );
    if (rowId == null && history.hasRowIds) return null;
    return (
      rowId: rowId,
      laterTurns: rowId == null ? shownLater : history.laterUserTurns(rowId),
      ordinal: ordinal,
      maxRowId: history.maxRowId,
    );
  }

  /// Edit or restore a stored user turn (F17, Desktop rewind semantics):
  /// a live turn is interrupted first, then exactly ONE truncating
  /// `prompt.submit` goes out for [target] through the same owned path Retry
  /// uses. The archived turns leave the view at once (Desktop's
  /// `applyRewindOptimistic`) and come back if the send fails. The composer
  /// is never consumed.
  Future<bool> rewindUserTurn({
    required NgUserItem item,
    required String text,
    required NgRewindTarget target,
  }) async {
    final runtime = runtimeId;
    if (runtime == null) return false;
    if (running) {
      await stop(parkLocalQueue: false);
      for (var i = 0; i < 50 && running && !_disposed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (_disposed || running) return false;
    } else {
      // Best-effort interrupt before the rewind, matching Classic and Desktop's
      // runRewindSubmit when a detached/remote turn may still be running.
      try {
        await gateway.call('session.interrupt', {
          'session_id': runtime,
          if (gateway.sessionAuthority)
            'execution_generation': ?_executionGeneration,
        });
      } catch (_) {
        // The submit path still gates on the gateway's own busy state.
      }
      if (_disposed) return false;
    }
    final index = target.rowId == null ? -1 : items.indexOf(item);
    final archived = index < 0 ? const <NgItem>[] : items.sublist(index);
    if (index >= 0) {
      items.removeRange(index, items.length);
      _changedNow();
    }
    final sent = await send(
      text,
      promptParams: Map<String, Object>.from(
        buildRewindParams(
          RewindPlan.resolved(
            rowId: target.rowId,
            sourceText: item.text,
            originalOrdinal: target.ordinal,
          ),
          confirmDeepTruncate: target.laterTurns,
        ),
      ),
    );
    if (!sent && !_disposed && archived.isNotEmpty) {
      // Desktop's rollback: the transcript as it was, and why.
      final failed = items.whereType<NgUserItem>().lastOrNull;
      if (failed != null && failed.failure != null) {
        error = failed.failure;
        items.remove(failed);
      }
      items.insertAll(index.clamp(0, items.length), archived);
      _changedNow();
    }
    return sent;
  }

  bool get _answerOwnerCurrent =>
      !_disposed &&
      draftOwnerCurrent &&
      sendOwner?.call() != false &&
      receiveOwner?.call() != false;

  bool _answer(Map<String, dynamic> result) {
    final current = request;
    if (current == null || !_answerOwnerCurrent) return false;
    final binding = _bindingEpoch;
    final socket = gateway.socket;
    final epoch = socket?.socketEpoch;
    final identity = sendOwnerIdentity?.call();
    bool ownsAnswer() =>
        _answerOwnerCurrent &&
        identical(identity, sendOwnerIdentity?.call()) &&
        binding == _bindingEpoch &&
        identical(socket, gateway.socket) &&
        epoch == socket?.socketEpoch;
    var ok = current.request.raw.respond(result, maySend: ownsAnswer);
    if (!ok &&
        gateway.socket?.isConnected == true &&
        !gateway.isRequestAnswerUnsupported) {
      // Fallback for an open request whose original frame/socket was missed:
      // proxy the response via `request.answer` (`prompt_voice.py:301`).
      unawaited(
        gateway.answerOpenRequest(
          id: current.request.id,
          result: result,
          maySend: ownsAnswer,
        ),
      );
      ok = true;
    }
    // Not sent: the card stays so "try again" can (#531).
    if (!ok) return false;
    gateway.forgetRequest(current.request.id);
    request = null;
    _surfacePendingRequest();
    gateway.noteChatActivityChanged();
    _changed();
    return ok;
  }

  /// Session ids the gateway moved this chat to (context compression):
  /// prompts naming one are still this chat's (#531).
  final Set<String> _continuationIds = {};

  void _adoptContinuationId(String raw) {
    final id = raw.trim();
    if (id.isEmpty || id == storedId || !_continuationIds.add(id)) return;
    if (_continuationIds.length > 16) {
      _continuationIds.remove(_continuationIds.first);
    }
    // A prompt that arrived under the new id before this chat knew it.
    _surfacePendingRequest();
  }

  /// Shows the next request this chat still owes an answer to, once the one
  /// on screen is gone: a second prompt that arrived meanwhile replaced or
  /// queued behind it and must not be lost (#531).
  void _surfacePendingRequest() {
    if (request != null || _disposed) return;
    for (final pending in gateway.openRequests.values.toList()) {
      if (PhoneToolRequestBroker.handles(pending)) continue;
      _onServerRequest(pending);
      if (request != null) return;
    }
  }

  final Set<String> _acknowledgedApprovals = <String>{};
  static const int _maxAcknowledgedApprovals = 128;

  /// Sends `approval.received` (`prompt_voice.py:328`) once [visible] is
  /// actually rendered on screen in the foreground, deduplicated per socket
  /// epoch and approval request id. Local phone-use approvals and older
  /// gateways (`-32601`) are skipped cleanly with no error noise.
  Future<bool> acknowledgeApprovalVisible(NgInputRequest visible) async {
    if (_disposed ||
        !identical(request, visible) ||
        visible.kind != NgRequestKind.approval ||
        visible.request.method != 'approval' ||
        PhoneToolRequestBroker.handles(visible.request) ||
        gateway.isApprovalReceivedUnsupported) {
      return false;
    }
    final sid = (visible.request.sessionId?.trim().isNotEmpty == true)
        ? visible.request.sessionId!.trim()
        : (runtimeId?.trim() ?? '');
    final queueId = visible.request.params['request_id']?.toString().trim();
    final reqId = (queueId != null && queueId.isNotEmpty)
        ? queueId
        : visible.request.id.trim();
    if (sid.isEmpty || reqId.isEmpty) return false;
    final epoch = gateway.socket?.socketEpoch ?? 0;
    final key = '$epoch|$reqId';
    if (!_acknowledgedApprovals.add(key)) return false;
    while (_acknowledgedApprovals.length > _maxAcknowledgedApprovals) {
      _acknowledgedApprovals.remove(_acknowledgedApprovals.first);
    }
    final ack = await gateway.acknowledgeApprovalReceived(
      sessionId: sid,
      requestId: reqId,
    );
    if (!ack &&
        !_disposed &&
        !gateway.isApprovalReceivedUnsupported &&
        gateway.socket?.isConnected != true) {
      _acknowledgedApprovals.remove(key);
    }
    return ack;
  }

  bool answerApproval(String choice, {NgInputRequest? expected}) {
    final current = request;
    if (current != null && PhoneToolRequestBroker.handles(current.request)) {
      return _answerPhoneTool(current, choice, expected);
    }
    if (expected != null && !identical(current, expected)) return false;
    return _answer({'choice': choice});
  }

  // ── Phone use (client.tool) ──────────────────────────────────────────
  // The broker owns policy/execution; this chat only proves ownership and
  // shows the approval card (the same card and fences as a command approval).

  void _acceptPhoneTool(NgServerRequest req) {
    bool current() =>
        !_disposed &&
        draftOwnerCurrent &&
        (req.sessionId == runtimeId || req.sessionId == storedId);
    unawaited(
      PhoneToolRequestBroker.instance.accept(
        req,
        PhoneToolOwner(
          isCurrent: current,
          isOpen: (r) => identical(gateway.openRequests[r.id]?.raw, r.raw),
          present: (_) {
            final parsed = NgInputRequest.parse(req);
            if (parsed == null ||
                !current() ||
                !identical(gateway.openRequests[req.id]?.raw, req.raw)) {
              return false;
            }
            request = parsed;
            gateway.noteChatActivityChanged();
            _changedNow();
            return true;
          },
          withdraw: (requestId) {
            if (_disposed) return;
            if (request?.request.id == requestId) request = null;
            gateway.noteChatActivityChanged();
            _changed();
          },
          settled: gateway.forgetRequest,
        ),
      ),
    );
  }

  bool _answerPhoneTool(
    NgInputRequest current,
    String choice,
    NgInputRequest? expected,
  ) {
    if (_disposed ||
        !draftOwnerCurrent ||
        current.kind != NgRequestKind.approval ||
        (expected != null && !identical(current, expected)) ||
        !identical(
          gateway.openRequests[current.request.id]?.raw,
          current.request.raw,
        )) {
      return false;
    }
    request = null;
    unawaited(
      PhoneToolRequestBroker.instance.decide(
        current.request.id,
        allow: choice == 'once',
      ),
    );
    gateway.noteChatActivityChanged();
    _changed();
    return true;
  }

  /// Answers this chat's waiting setup card [requestId] on the socket it
  /// arrived on. False when that card is no longer the one waiting here
  /// (withdrawn, answered elsewhere, or replaced by a newer card) or the
  /// answer did not go out.
  bool answerSetupBeat(String requestId, Map<String, dynamic> result) =>
      sendSetupBeat(requestId, result) == SetupBeatSend.sent;

  /// Sends [result] for this chat's waiting setup card [requestId]. The
  /// card closes only once the answer went out; a send that failed keeps it
  /// to be answered again, as the Desktop's setup-beat store does.
  SetupBeatSend sendSetupBeat(String requestId, Map<String, dynamic> result) {
    final current = request;
    if (current == null ||
        current.kind != NgRequestKind.setupBeat ||
        current.request.id != requestId ||
        !gateway.openRequests.containsKey(requestId)) {
      return SetupBeatSend.closed;
    }
    if (!current.request.raw.respond(result)) return SetupBeatSend.failed;
    gateway.forgetRequest(current.request.id);
    request = null;
    gateway.noteChatActivityChanged();
    _changed();
    return SetupBeatSend.sent;
  }

  /// A message sent while a setup card waits closes it unanswered with
  /// `{wrote_instead: true}`: the backend ends the card's turn and the
  /// message runs as the next one (Desktop's yieldSetupBeatToMessage). True
  /// when a card closed.
  bool yieldSetupBeatToMessage() {
    final current = request;
    if (current == null || current.kind != NgRequestKind.setupBeat) {
      return false;
    }
    return sendSetupBeat(current.request.id, const {'wrote_instead': true}) ==
        SetupBeatSend.sent;
  }

  bool answerClarify(List<List<String>> answers) {
    final current = request;
    if (current == null) return false;
    final texts = answers
        .map(
          (picked) => switch (picked.length) {
            0 => '',
            1 => picked.single,
            _ => jsonEncode(picked),
          },
        )
        .toList();
    final batch = current.questions.any((q) => q.qid != null);
    return _answer(
      batch
          ? {
              'answers': {
                for (var i = 0; i < current.questions.length; i++)
                  current.questions[i].qid ?? '$i': i < texts.length
                      ? texts[i]
                      : '',
              },
            }
          : {'answer': texts.isEmpty ? '' : texts.first},
    );
  }

  bool cancelClarify() => _answer(const {});

  String? clarifyAttachmentSessionId(NgInputRequest target) {
    final explicit = target.request.sessionId?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final runtime = runtimeId?.trim();
    if (runtime != null && runtime.isNotEmpty) return runtime;
    return null;
  }

  bool canAttachToClarify(NgInputRequest target) {
    if (_disposed || !draftOwnerCurrent) return false;
    if (target.kind != NgRequestKind.clarify) return false;
    if (!identical(request, target)) return false;
    if (!identical(
      gateway.openRequests[target.request.id]?.raw,
      target.request.raw,
    )) {
      return false;
    }
    if (!gateway.canAttachFileNow) return false;
    return clarifyAttachmentSessionId(target) != null;
  }

  Future<AttachmentUploadReceipt> attachToClarify({
    required NgInputRequest target,
    required AttachmentDraft draft,
    required String dataUrl,
  }) async {
    if (!canAttachToClarify(target)) {
      throw StateError(ngL.ng_gap_clarify_request_expired);
    }
    final sessionId = clarifyAttachmentSessionId(target)!;
    final result = await gateway.callGuarded(
      'file.attach',
      {
        'session_id': sessionId,
        'name': draft.name,
        'path': '',
        'data_url': dataUrl,
      },
      timeout: const Duration(minutes: 2),
      maySend: () => canAttachToClarify(target),
    );
    if (!canAttachToClarify(target)) {
      throw StateError(ngL.ng_gap_clarify_request_expired);
    }
    final refText = result['ref_text']?.toString() ?? '';
    final path = result['path']?.toString() ?? '';
    if (result['attached'] != true ||
        refText.trim().isEmpty ||
        path.trim().isEmpty) {
      throw StateError(ngL.ng_release_attachment_not_attached(draft.name));
    }
    final attachment = RemoteFileAttachment(
      name: result['name']?.toString() ?? draft.name,
      path: path,
      refText: refText,
      uploaded: result['uploaded'] == true,
    );
    return AttachmentUploadReceipt(refText: clarifyImageReference(attachment));
  }

  bool answerValue(String value) => _answer({'value': value});

  bool answerSaveLogin(String identifier, String password) => _answer({
    'value': password.isEmpty
        ? ''
        : jsonEncode({'identifier': identifier, 'password': password}),
  });

  String? _modelConfirmationToken;
  String? _modelConfirmationKey;
  bool _modelConfirmationSent = false;
  String? _retainedModelKey;
  Map<String, dynamic>? _retainedModelMutation;

  /// Switches this chat's model (and provider) without showing an unconfirmed
  /// choice as though it were active.
  Future<NgModelSwitchResult> setModel({
    required String provider,
    required String model,
    bool confirm = false,
  }) async {
    final previousModel = this.model;
    final previousProvider = this.provider;
    final key = '$provider/$model';
    if (_retainedModelKey != null && _retainedModelKey != key) {
      _clearRetainedModelMutation();
      _clearModelConfirmation();
    } else if (!confirm &&
        (_modelConfirmationKey != key || !_modelConfirmationSent)) {
      _clearModelConfirmation();
    }
    if (runtimeId == null && storedId == null) {
      _pickedModel = model;
      _pickedProvider = provider;
      this.model = model;
      this.provider = provider;
      _changed();
      return const NgModelSwitchDone();
    }
    if (runtimeId == null) await _attach();
    final id = runtimeId;
    if (id == null) {
      return _finishModelSwitch(
        NgModelSwitchFailed(
          ngL.ng_model_switch_not_connected,
          clearConfirmation: false,
        ),
        previousModel,
        previousProvider,
        provider,
        model,
      );
    }
    final result = await _sendModelSwitch(
      id,
      provider: provider,
      model: model,
      confirm: confirm,
      confirmationKey: key,
    );
    return _finishModelSwitch(
      result,
      previousModel,
      previousProvider,
      provider,
      model,
    );
  }

  NgModelSwitchResult _finishModelSwitch(
    NgModelSwitchResult result,
    String? previousModel,
    String? previousProvider,
    String provider,
    String model,
  ) {
    switch (result) {
      case NgModelSwitchDone(:final resolvedModel, :final info) ||
          NgModelSwitchDeferred(:final resolvedModel, :final info):
        this.model = resolvedModel ?? model;
        this.provider = provider;
        if (info != null) _withInfo(info);
        _clearModelConfirmation();
      case NgModelSwitchNeedsConfirmation():
        this.model = previousModel ?? this.model;
        this.provider = previousProvider ?? this.provider;
      case NgModelSwitchFailed(:final message, :final clearConfirmation):
        this.model = previousModel ?? this.model;
        this.provider = previousProvider ?? this.provider;
        error = message;
        if (clearConfirmation) _clearModelConfirmation();
    }
    _changed();
    return result;
  }

  static Map<String, dynamic>? _infoMap(Object? raw) =>
      raw is Map<String, dynamic>
      ? raw
      : raw is Map
      ? Map<String, dynamic>.from(raw)
      : null;

  static String? _nonEmptyString(Object? raw) {
    final value = raw is String ? raw : null;
    return value == null || value.isEmpty ? null : value;
  }

  Future<NgModelSwitchResult> _sendModelSwitch(
    String id, {
    required String provider,
    required String model,
    required bool confirm,
    required String confirmationKey,
  }) async {
    if (gateway.sessionAuthority) {
      return _mutateModel(
        id,
        provider: provider,
        model: model,
        confirm: confirm,
        confirmationKey: confirmationKey,
      );
    }
    try {
      final result = await gateway.call('config.set', {
        'session_id': id,
        'key': 'model',
        'value': WsClient.buildSessionModelValue(
          provider: provider,
          model: model,
        ),
        if (confirm) 'confirm_expensive_model': true,
      });
      if (result['confirm_required'] == true) {
        return NgModelSwitchNeedsConfirmation(
          result['confirm_message']?.toString() ??
              result['warning']?.toString() ??
              ngL.ng_model_confirmation_required,
        );
      }
      final info = _infoMap(result['info']);
      final resolved = _nonEmptyString(result['model']);
      if (result['status']?.toString() == 'deferred') {
        return NgModelSwitchDeferred(resolvedModel: resolved, info: info);
      }
      return NgModelSwitchDone(resolvedModel: resolved, info: info);
    } on JsonRpcError catch (e) {
      if (_modelErrorIs(e, 'use_session_mutation_model')) {
        return _mutateModel(
          id,
          provider: provider,
          model: model,
          confirm: confirm,
          confirmationKey: confirmationKey,
        );
      }
      return NgModelSwitchFailed(_clean(e));
    } catch (e) {
      return NgModelSwitchFailed(_clean(e), clearConfirmation: false);
    }
  }

  static bool _modelErrorIs(JsonRpcError error, String reason) =>
      error.reason == reason || error.message == reason;

  Future<NgModelSwitchResult> _mutateModel(
    String id, {
    required String provider,
    required String model,
    required bool confirm,
    required String confirmationKey,
  }) async {
    if (_revision == null || _executionGeneration == null) await _attach();
    if (_revision == null || _executionGeneration == null) {
      return NgModelSwitchFailed(
        ngL.ng_model_switch_not_connected,
        clearConfirmation: false,
      );
    }
    var retried = false;
    while (true) {
      final useToken =
          _modelConfirmationKey == confirmationKey &&
          _modelConfirmationToken != null &&
          _modelConfirmationToken!.isNotEmpty &&
          (confirm || _modelConfirmationSent);
      if (useToken) _modelConfirmationSent = true;
      final token = useToken ? _modelConfirmationToken : null;
      final retained = _retainedModelKey == confirmationKey
          ? _retainedModelMutation
          : null;
      final retainedPayload = retained?['payload'];
      final retainedToken = retainedPayload is Map
          ? retainedPayload['confirm']?.toString()
          : null;
      final params =
          retained != null &&
              retained['session_id'] == id &&
              retainedToken == token
          ? retained
          : <String, dynamic>{
              'session_id': id,
              'request_id': const Uuid().v4(),
              'expected_revision': _revision,
              'expected_generation': _executionGeneration,
              'operation': 'model',
              'payload': <String, dynamic>{
                'model': model,
                'provider': provider,
                'confirm': ?token,
              },
            };
      _retainedModelKey = confirmationKey;
      _retainedModelMutation = params;
      try {
        final result = await gateway.call('session.mutate', params);
        _clearRetainedModelMutation();
        if (useToken) _clearModelConfirmation();
        _withAuthority(result);
        final status = result['status']?.toString();
        if (status == 'confirmation_required') {
          _modelConfirmationKey = confirmationKey;
          _modelConfirmationToken = result['confirm']?.toString();
          _modelConfirmationSent = false;
          return NgModelSwitchNeedsConfirmation(
            result['confirm_message']?.toString() ??
                result['warning']?.toString() ??
                ngL.ng_model_confirmation_required,
          );
        }
        final info = _infoMap(result['info']);
        final resolved = _nonEmptyString(result['model']);
        if (status == 'deferred') {
          return NgModelSwitchDeferred(resolvedModel: resolved, info: info);
        }
        return NgModelSwitchDone(resolvedModel: resolved, info: info);
      } on JsonRpcError catch (e) {
        final fence =
            _modelErrorIs(e, 'revision_conflict') ||
            _modelErrorIs(e, 'stale_generation');
        if (fence && !retried) {
          final sentRev = params['expected_revision'];
          final sentGen = params['expected_generation'];
          _clearRetainedModelMutation();
          _withAuthority(e.data);
          retried = true;
          if (_revision != null &&
              _executionGeneration != null &&
              (_revision != sentRev || _executionGeneration != sentGen)) {
            continue;
          }
        }
        final settledByOwner = e.reason != null;
        if (settledByOwner) _clearRetainedModelMutation();
        return NgModelSwitchFailed(
          _clean(e),
          clearConfirmation: settledByOwner,
        );
      } catch (e) {
        return NgModelSwitchFailed(_clean(e), clearConfirmation: false);
      }
    }
  }

  void _clearRetainedModelMutation() {
    _retainedModelKey = null;
    _retainedModelMutation = null;
  }

  void _clearModelConfirmation() {
    _modelConfirmationToken = null;
    _modelConfirmationKey = null;
    _modelConfirmationSent = false;
  }

  /// Switches this chat's thinking level.
  Future<void> setReasoning(String effort) async {
    final previous = reasoningEffort;
    final previousWire = reasoningEffortWire;
    reasoningEffort = effort;
    reasoningEffortWire = '';
    _changed();
    if (runtimeId == null && storedId == null) {
      _pickedEffort = effort;
      return;
    }
    if (runtimeId == null) await _attach();
    if (runtimeId == null) {
      reasoningEffort = previous;
      reasoningEffortWire = previousWire;
      _changed();
      throw StateError(ngL.ng_model_switch_not_connected);
    }
    try {
      await gateway.call('config.set', {
        'session_id': runtimeId,
        'key': 'reasoning',
        'value': effort,
      });
    } catch (_) {
      reasoningEffort = previous;
      reasoningEffortWire = previousWire;
      _changed();
      rethrow;
    }
  }

  /// Renames the chat.
  Future<void> rename(String newTitle) async {
    final id = storedId;
    if (id == null) return;
    final saved = await gateway.api.renameSession(
      sessionId: id,
      title: newTitle,
    );
    title = saved;
    _changed();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final item in queued) {
      if (item.attachments.isNotEmpty) {
        unawaited(attachmentService.removeAll(item.attachments));
      }
    }
    _inlineBots.dispose();
    _unregisterPreviewHandler?.call();
    _unregisterPreviewHandler = null;
    agentBrowser.dispose();
    _gatewayHtmlPreview?.dispose();
    gateway.unregisterChat(this);
    SystemSleepGate.instance.removeListener(_onSleepGate);
    SystemSleepGate.instance.releaseReconcile(this);
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    kanban.dispose();
    super.dispose();
  }
}

/// The events after [from] for [runtimeId], oldest first, when the replay
/// proves none is missing; null when the gap can't be trusted and the chat
/// must be read again (Kyllene's EventReplay): truncated, another or missing
/// epoch, `latest_seq` below [from], an incomplete replay, a hole in the seqs
/// or another session's event.
List<StreamEvent>? ngParseReplay(
  Map<String, dynamic> reply,
  String runtimeId,
  int from,
  String? epoch,
) {
  final latest = reply['latest_seq'];
  final events = reply['events'];
  if (latest is! num || events is! List) return null;
  if (reply['truncated'] != false) return null;
  final replyEpoch = reply['epoch']?.toString();
  if (epoch != null && replyEpoch != epoch) return null;
  if (latest < from) return null;
  var cursor = from;
  final missed = <StreamEvent>[];
  for (final raw in events) {
    if (raw is! Map) return null;
    final frame = Map<String, dynamic>.from(raw);
    if (frame['session_id'] != runtimeId) return null;
    final seq = frame['seq'];
    if (seq is! int) return null;
    if (seq <= cursor) continue;
    if (seq != cursor + 1) return null;
    cursor = seq;
    final event = WsClient.parseGatewayEvent(frame);
    if (event == null) return null;
    missed.add(event);
  }
  // A syntactically valid prefix is still incomplete when the server says it
  // had later events. Reload rather than silently advancing over missing work.
  if (cursor != latest) return null;
  return missed;
}

/// Where a canonical session's event stream stands for this chat: the
/// session's own replay epoch and the last sequence applied (or covered by
/// an accepted snapshot).
@immutable
class NgReplayCursor {
  final String epoch;
  final int sequence;
  const NgReplayCursor(this.epoch, this.sequence);

  @override
  bool operator ==(Object other) =>
      other is NgReplayCursor &&
      other.epoch == epoch &&
      other.sequence == sequence;

  @override
  int get hashCode => Object.hash(epoch, sequence);
}

/// The canonical events after [from] in [epoch] for [sessionId], oldest
/// first, when the owner's `session.events.since` reply proves none is
/// missing; null when a snapshot is needed instead: `snapshot_required` or
/// `truncated`, another epoch (a restart or new stream), a frame of another
/// epoch or session, a hole, or fewer events than `last_sequence` promises.
List<StreamEvent>? ngParseCanonicalReplay(
  Map<String, dynamic> reply,
  String sessionId,
  String epoch,
  int from,
) {
  if (reply['snapshot_required'] != false || reply['truncated'] != false) {
    return null;
  }
  final rawReplayEpoch = reply['replay_epoch'];
  final rawLegacyEpoch = reply['epoch'];
  final replyEpoch = rawReplayEpoch is String && rawReplayEpoch.isNotEmpty
      ? rawReplayEpoch
      : rawLegacyEpoch is String && rawLegacyEpoch.isNotEmpty
      ? rawLegacyEpoch
      : null;
  if (replyEpoch != epoch) return null;
  final latest = reply['last_sequence'] ?? reply['latest_seq'];
  final events = reply['events'];
  if (latest is! int || events is! List || latest < from) return null;
  var cursor = from;
  final missed = <StreamEvent>[];
  for (final raw in events) {
    if (raw is! Map) return null;
    final frame = Map<String, dynamic>.from(raw);
    if (frame['session_id'] != sessionId) return null;
    if (frame['replay_epoch'] != epoch) return null;
    final seq = frame['seq'];
    if (seq is! int) return null;
    if (seq <= cursor) continue;
    if (seq != cursor + 1) return null;
    cursor = seq;
    final event = WsClient.parseGatewayEvent(frame);
    if (event == null) return null;
    missed.add(event);
  }
  if (cursor != latest) return null;
  return missed;
}
