part of 'remote_workspace.dart';

/// Bot Mode / rooms / Bot Desktop / routines (`F11`): typed gateway calls,
/// scoped to the bound [WorkspaceTarget] so a late reply never lands on a
/// different account or profile. Every RPC is sent with the target profile
/// explicit in params (the Desktop rewrites `profile` per `requestForBot`);
/// launch-home methods are sent with no profile param at all.
final class WorkspaceBotsUnsupported extends WorkspaceException {
  const WorkspaceBotsUnsupported(super.reason);
}

String botHandleFor(String name) => name == 'default' ? 'hermes' : name;

/// Groups another profile's gateway owns, per connection socket. The server
/// keeps one group store per profile, and Hermes Desktop makes a group on the
/// profile selected there, so a group is not always on the launch home. Every
/// later call on such a group names its profile, as Desktop does
/// (`canonical-groups.ts` `canonicalGroupRequest`).
final class _RoomHomes {
  /// room id -> the profile whose gateway owns it. Launch-home rooms are absent.
  final byRoom = <String, String>{};

  /// profile -> its groups as last read without a failure. A profile that
  /// cannot answer one read keeps these, so its groups stay routed.
  final byProfile = <String, List<RoomSummary>>{};
  List<RoomSummary> elsewhere = const [];
  String profilesKey = '';
  DateTime? read;

  /// Raised by every read that starts and every call that changes the list.
  /// A read commits only while its own value still stands, so an older answer
  /// never replaces a newer one.
  int epoch = 0;

  /// The read in flight for [readingKey]; a second list refresh joins it.
  Future<void>? reading;
  String readingKey = '';

  /// When a group a call could not find was last looked for.
  DateTime? located;
}

/// Kept per connection owner, not per socket: a reconnect opens a new socket
/// under the same owner, and a group that is open must stay routed across it.
final _roomHomes = Expando<_RoomHomes>('roomHomes');

/// How long one read of the other profiles' groups is reused. Each read is a
/// forwarded call per profile, so list refreshes share it.
const roomsElsewhereMaxAge = Duration(seconds: 30);

/// Most profiles asked for their groups in one read.
const roomsElsewhereMaxProfiles = 24;

/// Most groups read from one profile.
const roomListMaxRooms = 500;

/// Most pages read from one profile, whatever offsets the gateway returns.
const roomListMaxPages = 20;

/// How long one profile may take to list its groups.
const roomsElsewhereTimeout = Duration(seconds: 8);

/// How soon a read that some profile failed is tried again.
const roomsElsewhereRetryAge = Duration(seconds: 10);

/// How often a group that a call could not find is looked for again.
const roomLocateMinGap = Duration(seconds: 20);

/// How a lease names its holder: the first 12 hex of sha256(viewer id)
/// (`tools/bot_desktop/lease.py` public view). The id itself never leaves the
/// connection that minted it.
String botDisplayViewerHash(String viewerId) =>
    sha256.convert(utf8.encode(viewerId)).toString().substring(0, 12);

/// One session attached to a [BotRosterProfile] returned by `profiles.list`
/// (`include_sessions: true`).
final class BotRosterSession {
  const BotRosterSession({
    required this.id,
    this.title = '',
    this.preview = '',
    this.lastActive = 0,
    this.isCanonical = false,
    this.isWorker = false,
  });

  final String id;
  final String title;
  final String preview;
  final double lastActive;
  final bool isCanonical;
  final bool isWorker;

  String get displayTitle {
    final t = title.trim();
    if (t.isNotEmpty) return t;
    final p = preview.trim();
    if (p.isNotEmpty) return p;
    if (isCanonical) return botCanonicalChatTitle;
    return id;
  }

  static BotRosterSession? tryFromJson(
    Object? raw, {
    bool isCanonical = false,
    bool isWorker = false,
  }) {
    if (raw is! Map) return null;
    final rawId = raw['id'] ?? raw['session_id'] ?? raw['resolved_id'];
    final id = rawId is String ? rawId.trim() : '';
    if (id.isEmpty) return null;
    final title = (raw['title'] as String? ?? '').trim();
    final preview = (raw['preview'] as String? ?? '').trim();
    final lastActive = (raw['last_active'] as num?)?.toDouble() ?? 0;
    return BotRosterSession(
      id: id,
      title: title,
      preview: preview,
      lastActive: lastActive,
      isCanonical: isCanonical || raw['is_canonical'] == true,
      isWorker: isWorker || raw['is_worker'] == true,
    );
  }
}

final class BotRosterProfile {
  const BotRosterProfile({
    required this.name,
    required this.path,
    required this.isDefault,
    this.model = '',
    this.provider = '',
    this.description = '',
    this.displayName = '',
    this.skillCount = 0,
    this.hasAvatar = false,
    this.canonicalSessionId,
    this.workerSessionId,
    this.lastSessionPreview,
    this.activityPreview,
    this.sessions = const [],
    this.look = const {},
    this.lookRevision,
    this.aresMeta = const {},
    this.aresRevision,
    this.lastActive = 0,
  });

  final String name;
  final String path;
  final bool isDefault;
  final String model;
  final String provider;
  final String description;
  final String displayName;
  final int skillCount;
  final bool hasAvatar;
  final String? canonicalSessionId;
  final String? workerSessionId;
  final String? lastSessionPreview;

  /// The preview of the bot's latest activity: the fresher of its Bot Chat
  /// and its last session (Desktop's `botActivitySession`).
  final String? activityPreview;

  /// Sessions returned for this agent by `profiles.list` (`include_sessions: true`),
  /// deduplicated by session id.
  final List<BotRosterSession> sessions;

  /// Hermes Desktop's per-bot record, `ui_meta['hermes-bots']` in the
  /// profile's profile.yaml: title, avatar shape/colour, pin, section.
  final Map<String, dynamic> look;

  /// The gateway's CAS revision of [look]; null on a gateway that has no
  /// `ui_meta_revisions` (no compare-and-set: a plain write).
  final int? lookRevision;

  /// Ares's own per-agent record, `ui_meta['ares']`: the Pantheon avatar
  /// (`avatar: pantheon:<god>`, `tone`) and the hash of the picture Ares
  /// published for other apps (`asset_sha`). Desktop's record is untouched.
  final Map<String, dynamic> aresMeta;

  /// The gateway's CAS revision of [aresMeta]; null without revisions.
  final int? aresRevision;

  /// Newest `last_active` (seconds) of the bot's Bot Chat and last session.
  final double lastActive;

  String get handle => botHandleFor(name);

  /// The Bot Mode title Desktop shows: the record's title, else the
  /// profile's display name, else its id.
  String get title {
    final own = look['title'];
    if (own is String && own.trim().isNotEmpty) return own.trim();
    return displayName.isNotEmpty && displayName != name ? displayName : name;
  }

  String? get lookShape => _lookString('shape');
  String? get lookColor => _lookString('color');
  bool get pinned => look['pinned'] == true;
  String? get sectionId => _lookString('sectionId');
  String? get sectionName => _lookString('sectionName');

  /// Desktop's roster order key (`sortRosterBots`): the newer of the bot's
  /// creation time and its last message, in milliseconds.
  double get activity {
    final created = look['created'];
    final made = created is num ? created.toDouble() : 0.0;
    return made > lastActive * 1000 ? made : lastActive * 1000;
  }

  /// This row with [next] as its record (an edit shown before the next
  /// roster read confirms it).
  BotRosterProfile withLook(Map<String, dynamic> next) => BotRosterProfile(
    name: name,
    path: path,
    isDefault: isDefault,
    model: model,
    provider: provider,
    description: description,
    displayName: displayName,
    skillCount: skillCount,
    hasAvatar: hasAvatar,
    canonicalSessionId: canonicalSessionId,
    workerSessionId: workerSessionId,
    lastSessionPreview: lastSessionPreview,
    activityPreview: activityPreview,
    sessions: sessions,
    look: Map<String, dynamic>.unmodifiable(next),
    lookRevision: lookRevision,
    aresMeta: aresMeta,
    aresRevision: aresRevision,
    lastActive: lastActive,
  );

  /// This row with [next] as its Ares record (shown before the next roster
  /// read confirms it).
  BotRosterProfile withAresMeta(Map<String, dynamic> next) => BotRosterProfile(
    name: name,
    path: path,
    isDefault: isDefault,
    model: model,
    provider: provider,
    description: description,
    displayName: displayName,
    skillCount: skillCount,
    hasAvatar: hasAvatar,
    canonicalSessionId: canonicalSessionId,
    workerSessionId: workerSessionId,
    lastSessionPreview: lastSessionPreview,
    activityPreview: activityPreview,
    sessions: sessions,
    look: look,
    lookRevision: lookRevision,
    aresMeta: Map<String, dynamic>.unmodifiable(next),
    aresRevision: aresRevision,
    lastActive: lastActive,
  );

  String? _lookString(String key) {
    final value = look[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  factory BotRosterProfile.fromJson(Map raw) {
    final name = raw['name'];
    if (name is! String || name.isEmpty) _fail(WorkspaceFailure.invalid);
    final path = raw['path'];
    final canonical = raw['canonical_session'];
    final lastSession = raw['last_session'];
    final worker = raw['worker_session'];
    final uiMeta = raw['ui_meta'];
    final bots = uiMeta is Map ? uiMeta['hermes-bots'] : null;
    final ares = uiMeta is Map ? uiMeta['ares'] : null;
    final revisions = raw['ui_meta_revisions'];
    double active(Object? session) =>
        session is Map ? (session['last_active'] as num?)?.toDouble() ?? 0 : 0;
    final lastActive = [
      active(canonical),
      active(lastSession),
    ].reduce((a, b) => a > b ? a : b);
    // Desktop's botActivitySession: the Bot Chat unless the last session is
    // newer.
    final activity = canonical is Map && lastSession is Map
        ? (active(canonical) >= active(lastSession) ? canonical : lastSession)
        : canonical is Map
        ? canonical
        : lastSession;
    final sessionsById = <String, BotRosterSession>{};
    void addSession(BotRosterSession? candidate) {
      if (candidate == null) return;
      final existing = sessionsById[candidate.id];
      if (existing == null) {
        sessionsById[candidate.id] = candidate;
        return;
      }
      sessionsById[candidate.id] = BotRosterSession(
        id: existing.id,
        title: existing.title.isNotEmpty ? existing.title : candidate.title,
        preview: existing.preview.isNotEmpty
            ? existing.preview
            : candidate.preview,
        lastActive: existing.lastActive >= candidate.lastActive
            ? existing.lastActive
            : candidate.lastActive,
        isCanonical: existing.isCanonical || candidate.isCanonical,
        isWorker: existing.isWorker || candidate.isWorker,
      );
    }

    if (raw['sessions'] is List) {
      for (final item in raw['sessions'] as List) {
        addSession(BotRosterSession.tryFromJson(item));
      }
    }
    addSession(BotRosterSession.tryFromJson(lastSession));
    addSession(BotRosterSession.tryFromJson(worker, isWorker: true));
    addSession(BotRosterSession.tryFromJson(canonical, isCanonical: true));
    return BotRosterProfile(
      name: name,
      path: path is String ? path : '',
      isDefault: raw['is_default'] == true,
      model: raw['model'] as String? ?? '',
      provider: raw['provider'] as String? ?? '',
      description: raw['description'] as String? ?? '',
      displayName:
          raw['display_name'] as String? ?? raw['displayName'] as String? ?? '',
      skillCount: (raw['skill_count'] as num?)?.toInt() ?? 0,
      hasAvatar: raw['has_avatar'] == true,
      canonicalSessionId: canonical is Map
          ? (canonical['id'] as String?) ??
                (canonical['resolved_id'] as String?)
          : null,
      workerSessionId: worker is Map ? worker['id'] as String? : null,
      lastSessionPreview: lastSession is Map
          ? lastSession['preview'] as String?
          : null,
      activityPreview: activity is Map && activity['preview'] is String
          ? activity['preview'] as String
          : null,
      sessions: List<BotRosterSession>.unmodifiable(sessionsById.values),
      look: bots is Map ? Map<String, dynamic>.unmodifiable(bots) : const {},
      lookRevision: revisions is Map
          ? switch (revisions['hermes-bots']) {
              final int n when n >= 0 => n,
              _ => 0,
            }
          : null,
      aresMeta: ares is Map
          ? Map<String, dynamic>.unmodifiable(
              ares.map((key, value) => MapEntry('$key', value)),
            )
          : const {},
      aresRevision: revisions is Map
          ? switch (revisions['ares']) {
              final int n when n >= 0 => n,
              _ => 0,
            }
          : null,
      lastActive: lastActive,
    );
  }
}

/// The name Desktop's `displayName` (labels.ts) gives [bot] on a single
/// gateway: its Bot Mode title, else its profile display name, else
/// "Hermes" for an untitled default profile, else its id with `-`/`_` read
/// as spaces and each word capitalised.
String botDesktopDisplayName(BotRosterProfile bot) {
  final own = bot.look['title'];
  if (own is String && own.trim().isNotEmpty) return own.trim();
  if (bot.displayName.trim().isNotEmpty) return bot.displayName.trim();
  if (bot.name.trim().toLowerCase() == 'default') return 'Hermes';
  return bot.name
      .replaceAll(RegExp(r'[-_]+'), ' ')
      .trim()
      .replaceAllMapped(RegExp(r'\b\w'), (match) => match[0]!.toUpperCase());
}

/// Desktop's `filterBots` (data.ts): [query], trimmed, lowercased and
/// without a leading `@`, matches a row by the title it shows (and Desktop's
/// spelling of it), its profile id, its @handle, its description and the
/// preview of its latest activity. The row's subtitle (model and provider)
/// and its last session's preview, which Ares shows, count too. Search
/// narrows the roster; it never re-ranks it.
List<BotRosterProfile> filterBotRoster(
  Iterable<BotRosterProfile> roster,
  String query,
) {
  final needle = query.trim().toLowerCase().replaceFirst(RegExp('^@'), '');
  if (needle.isEmpty) return roster.toList();
  return [
    for (final bot in roster)
      if ([
        bot.title,
        botDesktopDisplayName(bot),
        bot.name,
        bot.handle,
        bot.displayName,
        if (bot.look['description'] case final String own) own,
        bot.description,
        ?bot.activityPreview,
        ?bot.lastSessionPreview,
        bot.model,
        bot.provider,
      ].any((text) => text.toLowerCase().contains(needle)))
        bot,
  ];
}

/// The profile id grammar (`hermes_constants.PROFILE_ID_RE`, mirrored by
/// Desktop's `PROFILE_ID_ARG_RE`).
final botProfileIdPattern = RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$');

/// Desktop's `slugifyProfileName` (labels.ts at b7ee21c14e): the profile id
/// a typed bot name becomes. The name is NFC-normalised; each letter or
/// digit whose NFKD form, without its combining marks, is ASCII letters and
/// digits becomes those (`Résumé` → `resume`, `Ｂｏｔ２` → `bot2`, `ﬁ` →
/// `fi`); any other letter or digit becomes a `u<hex>` token of its NFC code
/// point (`小` → `u5c0f`); runs of `-` collapse; then Desktop's `slugify`
/// (lowercase, anything outside `a-z0-9_-` to `-`, no `-` at either end);
/// at most 64 characters, cut at a token boundary.
String botProfileSlug(String value) {
  final folded = unorm
      .nfc(value)
      .replaceAllMapped(_letterOrDigit, (match) {
        final ch = match[0]!;
        final base = unorm.nfkd(ch).replaceAll(_marks, '');
        return _asciiAlnum.hasMatch(base)
            ? base
            : '-u${ch.runes.first.toRadixString(16)}-';
      })
      .replaceAll(RegExp(r'-+'), '-');
  final slug = folded
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_-]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (slug.length <= 64) return slug;
  final cut = slug.substring(0, 64);
  final boundary = slug[64] == '-' ? 64 : cut.lastIndexOf('-');
  return (boundary > 0 ? cut.substring(0, boundary) : cut).replaceAll(
    RegExp(r'-+$'),
    '',
  );
}

final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _marks = RegExp(r'\p{M}+', unicode: true);
final _asciiAlnum = RegExp(r'^[a-zA-Z0-9]+$');

/// Desktop's `botProfileIdentity`: a name that is not plain ASCII cannot be
/// the profile id, so it becomes the title when the title is left empty.
({String slug, String title}) botProfileIdentity(String name, String title) {
  final entered = name.trim();
  final typed = title.trim();
  return (
    slug: botProfileSlug(entered),
    title: typed.isNotEmpty
        ? typed
        : (RegExp(r'[^\u0020-\u007e]').hasMatch(entered) ? entered : ''),
  );
}

/// A Bot Mode profile request the gateway refused, in its own words (shown
/// inline in the form that sent it).
final class BotProfileRefusal extends WorkspaceException {
  const BotProfileRefusal(this.code, this.message)
    : super(WorkspaceFailure.unavailable);
  final int code;
  final String message;
}

/// A `groups.*` room mutation the gateway refused, carrying its own message
/// and optional structured `data.reason` (such as `room_membership_conflict`
/// or `room_membership_busy`).
final class RoomRefusal extends WorkspaceException {
  const RoomRefusal(
    this.code,
    this.message, {
    this.reasonCode,
    this.detail,
    this.admitted,
    this.roomMissing = false,
  }) : super(WorkspaceFailure.unavailable);

  final int code;
  final String message;
  final String? reasonCode;
  final String? detail;

  /// The gateway that was asked does not hold this group.
  final bool roomMissing;

  /// Only an explicit false is proof that no user event was committed.
  final bool? admitted;

  /// Allowlisted, bounded plain text: gateway strings may contain credentials,
  /// URLs, terminal controls or tracebacks. Never interpolate them in Send UI.
  static String sendExplanation(int code, String? reason) => switch (code) {
    -32601 =>
      'This gateway does not support room messages. Update the gateway, then recheck.',
    401 || 403 =>
      'The gateway denied this room message. Check your connection permissions, then recheck.',
    5124 =>
      'The gateway that owns this room did not answer. Check its availability, then recheck.',
    4123 =>
      'The room worker is unavailable. Ask the gateway operator to check the worker, then recheck. The room control status is not worker readiness.',
    _ => switch (reason) {
      'runtime_coordination_required' =>
        'The room worker is unavailable. Ask the gateway operator to check the worker, then recheck.',
      'permission_denied' || 'profile_mismatch' =>
        'The gateway denied this room message. Check your connection permissions and selected account, then recheck.',
      'pending_approval' || 'room_approval_pending' =>
        'The room is waiting for approval. Review its pending actions, then recheck.',
      'room_not_found' =>
        'This room is no longer available. Recheck the room before sending.',
      _ =>
        'The gateway could not confirm this room message. Recheck the room before retrying.',
    },
  };

  /// True when the gateway refused because the room's revision changed behind
  /// our back (`RoomMembershipConflictError`).
  bool get isRevisionConflict =>
      reasonCode == 'room_membership_conflict' ||
      reasonCode == 'revision_conflict';
}

/// A `bot_relay.*` / `bot_delivery.*` RPC refusal preserving the gateway's
/// typed `data.reason` (from `bots/failure_reasons.py` / `methods_bot_relay.py`).
final class BotRelayRefusal extends WorkspaceException {
  const BotRelayRefusal(this.code, this.message, {this.reasonCode})
    : super(WorkspaceFailure.unavailable);

  final int code;
  final String message;
  final String? reasonCode;
}

/// `profiles.create`'s reply.
final class BotProfileCreated {
  const BotProfileCreated({required this.name, required this.warnings});
  final String name;
  final List<String> warnings;
}

/// One toggle in the profile editor's Skills, Toolsets or MCP list.
final class BotProfileToggle {
  const BotProfileToggle({
    required this.name,
    required this.enabled,
    this.label = '',
    this.detail = '',
  });
  final String name;
  final bool enabled;
  final String label;
  final String detail;
  BotProfileToggle withEnabled(bool on) =>
      BotProfileToggle(name: name, enabled: on, label: label, detail: detail);
}

/// `profiles.describe`: what Edit Profile's Advanced section shows.
final class BotProfileDescription {
  const BotProfileDescription({
    required this.description,
    required this.soul,
    required this.provider,
    required this.model,
    required this.skills,
    required this.toolsets,
    required this.mcpServers,
  });
  final String description;
  final String soul;
  final String provider;
  final String model;
  final List<BotProfileToggle> skills;
  final List<BotProfileToggle> toolsets;
  final List<BotProfileToggle> mcpServers;

  factory BotProfileDescription.fromJson(Map raw) {
    List<BotProfileToggle> toggles(Object? list, String label, String detail) =>
        [
          if (list is List)
            for (final item in list)
              if (item is Map && item['name'] is String)
                BotProfileToggle(
                  name: item['name'] as String,
                  enabled: item['enabled'] == true,
                  label: item[label] is String ? item[label] as String : '',
                  detail: item[detail] is String ? item[detail] as String : '',
                ),
        ];
    final model = raw['model'];
    return BotProfileDescription(
      description: raw['description'] as String? ?? '',
      soul: raw['soul'] as String? ?? '',
      provider: model is Map ? model['provider'] as String? ?? '' : '',
      model: model is Map ? model['default'] as String? ?? '' : '',
      skills: toggles(raw['skills'], 'name', ''),
      toolsets: toggles(raw['toolsets'], 'label', 'description'),
      mcpServers: toggles(raw['mcp_servers'], 'name', 'transport'),
    );
  }
}

/// `profiles.configure`'s reply: per-section results, and the expensive or
/// data-policy model gate (`confirm_required`, nothing written).
final class BotProfileConfigured {
  const BotProfileConfigured({
    required this.applied,
    this.confirmMessage,
    this.uiMetaConflict = false,
  });
  final Map<String, bool> applied;
  final String? confirmMessage;
  final bool uiMetaConflict;
  bool get confirmRequired => confirmMessage != null;
  List<String> get failed => [
    for (final e in applied.entries)
      if (!e.value) e.key,
  ];

  factory BotProfileConfigured.fromJson(Map raw) {
    final applied = raw['applied'];
    return BotProfileConfigured(
      applied: {
        if (applied is Map)
          for (final e in applied.entries)
            if (e.value is bool) '${e.key}': e.value as bool,
      },
      confirmMessage: raw['confirm_required'] == true
          ? (raw['confirm_message'] as String? ?? '')
          : null,
      uiMetaConflict: applied is Map && applied['ui_meta_conflicts'] is Map,
    );
  }
}

/// How a look save ended (Desktop's `serverOutcome`).
enum BotLookSave { persisted, failed, unsupported }

final class BotRoster {
  const BotRoster({
    required this.profiles,
    required this.botModeProtocol,
    required this.installId,
  });

  final List<BotRosterProfile> profiles;

  /// When true the gateway injects the teammate-messaging protocol itself;
  /// clients must NOT re-append the protocol to SOUL.md.
  final bool botModeProtocol;
  final String? installId;

  BotRosterProfile? find(String? name) =>
      name == null ? null : profiles.where((p) => p.name == name).singleOrNull;

  factory BotRoster.fromJson(Map raw) {
    final rawProfiles = raw['profiles'];
    if (rawProfiles is! List) _fail(WorkspaceFailure.invalid);
    return BotRoster(
      profiles: List.unmodifiable(
        rawProfiles.map((item) {
          if (item is! Map) _fail(WorkspaceFailure.invalid);
          return BotRosterProfile.fromJson(item);
        }),
      ),
      botModeProtocol: raw['bot_mode_protocol'] == true,
      installId: raw['install_id'] as String?,
    );
  }
}

/// One canonical Bot Chat resolution. [minted] says the chat was just created
/// by this call; [find] says an existing chat was adopted.
final class CanonicalChat {
  const CanonicalChat({
    required this.profile,
    required this.sessionId,
    required this.title,
    required this.minted,
  });

  final String profile;
  final String sessionId;
  final String title;
  final bool minted;
}

final class RoutineJob {
  const RoutineJob({
    required this.jobId,
    required this.name,
    this.schedule = '',
    this.nextRunAt,
    this.lastRunAt,
    this.lastStatus = '',
    this.lastError,
    this.enabled = true,
    this.state = '',
    this.repeat,
    this.promptPreview = '',
    this.deliver = '',
  });

  final String jobId;
  final String name;
  final String schedule;
  final String? nextRunAt;
  final String? lastRunAt;
  final String lastStatus;
  final String? lastError;
  final bool enabled;
  final String state;

  /// The gateway's own wording of the run limit (`cron/job_args.py`
  /// `_repeat_display`): `forever`, `once`, `3 times` or `1/3`. A string on
  /// the wire, never a count.
  final String? repeat;
  final String promptPreview;
  final String deliver;

  /// `[bot:<name>] <title>` → (bot, title). Untagged jobs keep an empty bot.
  static ({String bot, String title}) splitTags(String rawName) {
    final match = RegExp(
      r'^\[bot:([a-z0-9][a-z0-9_-]*)\]\s*(.*)$',
      caseSensitive: false,
    ).firstMatch(rawName.trim());
    if (match == null) return (bot: '', title: rawName.trim());
    return (bot: match.group(1)!.toLowerCase(), title: match.group(2)!.trim());
  }

  String get title => splitTags(name).title;

  String get bot => splitTags(name).bot;

  bool get isLegacyDelegated =>
      promptPreview.startsWith('You are running the scheduled routine "') &&
      bot.isNotEmpty;

  factory RoutineJob.fromJson(Map raw) {
    final name = raw['name'];
    if (name is! String || name.isEmpty) _fail(WorkspaceFailure.invalid);
    final jobId = raw['job_id'] ?? raw['id'] ?? raw['name'];
    return RoutineJob(
      jobId: jobId is String && jobId.isNotEmpty ? jobId : name,
      name: name,
      schedule: raw['schedule'] as String? ?? '',
      nextRunAt: raw['next_run_at'] as String?,
      lastRunAt: raw['last_run_at'] as String?,
      lastStatus: raw['last_status'] as String? ?? '',
      lastError: raw['last_error'] as String?,
      enabled: raw['enabled'] != false && raw['state'] != 'paused',
      state: raw['state'] as String? ?? '',
      repeat: switch (raw['repeat']) {
        final String text when text.trim().isNotEmpty => text.trim(),
        final num count => '$count',
        _ => null,
      },
      promptPreview:
          raw['prompt_preview'] as String? ?? raw['prompt'] as String? ?? '',
      deliver: raw['deliver'] as String? ?? '',
    );
  }
}

final class RoomMember {
  const RoomMember({
    required this.memberId,
    required this.profile,
    this.handle = '',
    this.displayName = '',
    this.target,
  });

  final String memberId;
  final String profile;
  final String handle;
  final String displayName;
  final Map<String, dynamic>? target;

  bool get isPeer => target?['kind'] == 'peer';

  String? get peerInstallationId {
    if (!isPeer) return null;
    final value = target?['installation_id'];
    return value is String && value.isNotEmpty ? value : null;
  }

  String? get peerCapabilityDigest {
    if (!isPeer) return null;
    final value = target?['capability_digest'];
    return value is String && value.isNotEmpty ? value : null;
  }

  String? get peerProfile {
    if (!isPeer) return null;
    final value = target?['profile'];
    return value is String && value.isNotEmpty ? value : profile;
  }

  String get title => displayName.isNotEmpty
      ? displayName
      : (handle.isNotEmpty ? handle : profile);

  factory RoomMember.fromJson(Map raw) {
    final profile = raw['profile'];
    if (profile is! String || profile.isEmpty) _fail(WorkspaceFailure.invalid);
    final memberId = raw['member_id'] ?? profile;
    return RoomMember(
      memberId: memberId is String && memberId.isNotEmpty ? memberId : profile,
      profile: profile,
      handle: raw['handle'] as String? ?? '',
      displayName: raw['display_name'] as String? ?? '',
      target: _memberTarget(raw['target']),
    );
  }

  /// A bare profile name (an older room) is that profile's local target.
  static Map<String, dynamic>? _memberTarget(Object? raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.isNotEmpty) {
      return {'kind': 'local', 'profile': raw};
    }
    return null;
  }
}

final class RoomCapabilities {
  const RoomCapabilities({
    required this.protocolVersion,
    required this.driver,
    required this.persistentProcess,
    required this.authorityGatewayId,
    required this.roomLink,
    required this.features,
    required this.methods,
    required this.maxLogLimit,
    required this.seatableProfiles,
  });

  final int protocolVersion;
  final bool driver;
  final bool persistentProcess;
  final String authorityGatewayId;
  final Map<String, dynamic> roomLink;
  final List<String> features;
  final List<String> methods;
  final int maxLogLimit;
  final List<String>? seatableProfiles;

  bool supports(String method) => methods.contains(method);

  /// Mirrors Desktop's `groupSeatsPeers` (`canonical-group-capabilities.ts:253`).
  /// Owning a cross-machine room requires a persistent driver that advertises
  /// `groups.peer.register`.
  bool get seatsPeers =>
      driver && persistentProcess && supports('groups.peer.register');

  /// Whether this gateway advertises the 30-day peer grant renewal horizon.
  bool get supportsPeerRenewalHorizon =>
      features.contains('peer_renewal_horizon');

  factory RoomCapabilities.fromJson(Map raw) {
    if (raw['protocol_version'] is! int) _fail(WorkspaceFailure.invalid);
    return RoomCapabilities(
      protocolVersion: raw['protocol_version'] as int,
      driver: raw['driver'] == true,
      persistentProcess: raw['persistent_process'] == true,
      authorityGatewayId: raw['authority_gateway_id'] as String? ?? '',
      roomLink: raw['room_link'] is Map
          ? Map<String, dynamic>.from(raw['room_link'])
          : const {},
      features: (raw['features'] is List ? raw['features'] as List : const [])
          .whereType<String>()
          .toList(),
      methods: (raw['methods'] is List ? raw['methods'] as List : const [])
          .whereType<String>()
          .toList(),
      maxLogLimit: (raw['max_log_limit'] as num?)?.toInt() ?? 500,
      seatableProfiles: raw['seatable_profiles'] is List
          ? List<String>.from(raw['seatable_profiles'] as List)
          : null,
    );
  }
}

final class RoomSummary {
  const RoomSummary({
    required this.roomId,
    required this.name,
    this.members = const [],
    this.authorityGatewayId = '',
    this.authorityEpoch = 1,
    this.revision = 0,
    this.createdAt,
    this.updatedAt,
    this.disbandedAt,
    this.latestSeq,
    this.adopted = false,
  });

  final String roomId;
  final String name;
  final List<RoomMember> members;
  final String authorityGatewayId;
  final int authorityEpoch;
  final int revision;
  final double? createdAt;
  final double? updatedAt;
  final double? disbandedAt;
  final int? latestSeq;
  final bool adopted;

  bool get disbanded => disbandedAt != null;

  factory RoomSummary.fromJson(Map raw) {
    final roomId = raw['room_id'];
    if (roomId is! String || roomId.isEmpty) _fail(WorkspaceFailure.invalid);
    return RoomSummary(
      roomId: roomId,
      name: raw['name'] as String? ?? roomId,
      members: raw['members'] is List
          ? [
              for (final m in raw['members'] as List)
                if (m is Map) RoomMember.fromJson(m),
            ]
          : const [],
      authorityGatewayId: raw['authority_gateway_id'] as String? ?? '',
      authorityEpoch: (raw['authority_epoch'] as num?)?.toInt() ?? 1,
      revision: (raw['revision'] as num?)?.toInt() ?? 0,
      createdAt: (raw['created_at'] as num?)?.toDouble(),
      updatedAt: (raw['updated_at'] as num?)?.toDouble(),
      disbandedAt: (raw['disbanded_at'] as num?)?.toDouble(),
      latestSeq: (raw['latest_seq'] as num?)?.toInt(),
      adopted: raw['adopted'] == true,
    );
  }
}

/// Server-enforced hosted group chat size and attachment limits
/// (`session_rules/hosted_attachments.py`, `gateway/hosted_room_discussion.py`).
const int roomMinMembers = 2;
const int roomMaxMembers = 6;
const int roomMaxAttachmentBytes = 15000000;
const int roomMaxAttachmentsPerMessage = 8;

/// What a pending room approval would authorise
/// (`apps/desktop/src/plugins/hermes-bots/canonical-group-approval.ts`).
/// Allow once is offered only when [reviewable] is true.
final class RoomApprovalPreview {
  const RoomApprovalPreview({
    required this.actualCommand,
    required this.description,
    required this.reviewable,
  });

  final String actualCommand;
  final String description;
  final bool reviewable;
}

final class RoomPendingApproval {
  const RoomPendingApproval({
    this.requestId,
    this.promptId,
    this.command = '',
    this.description = '',
    this.choices = const [],
  });

  final String? requestId;
  final String? promptId;
  final String command;
  final String description;
  final List<String> choices;

  factory RoomPendingApproval.fromJson(Map raw) => RoomPendingApproval(
    requestId: raw['request_id'] is String ? raw['request_id'] as String : null,
    promptId: raw['prompt_id'] is String ? raw['prompt_id'] as String : null,
    command: raw['command'] is String ? raw['command'] as String : '',
    description: raw['description'] is String
        ? raw['description'] as String
        : '',
    choices: raw['choices'] is List
        ? List<String>.unmodifiable(
            (raw['choices'] as List).whereType<String>(),
          )
        : const [],
  );
}

/// One row of `RoomDriverStatus.pending_actions`
/// (`tui_gateway/contracts/groups_bot_relay.py:244-255`).
final class RoomPendingAction {
  const RoomPendingAction({
    required this.kind,
    required this.memberId,
    required this.taskId,
    required this.executionGeneration,
    this.requestId,
    this.approval,
  });

  final String kind;
  final String memberId;
  final String taskId;
  final int executionGeneration;
  final String? requestId;
  final RoomPendingApproval? approval;

  String get identityKey => '$kind:$memberId:$taskId:$executionGeneration';

  static final _syntheticLabelRe = RegExp(r'^<[^>]+> \(');

  /// Mirrors Desktop's `canonicalApprovalPreview`: Allow once requires an
  /// exact matching request id AND either a real command or a synthetic tool
  /// label (`<tool> (...)`) paired with a non-empty description.
  RoomApprovalPreview get approvalPreview {
    final details = approval;
    final command = (details?.command ?? '').trim();
    final description = (details?.description ?? '').trim();
    final labelled = _syntheticLabelRe.hasMatch(command);
    final actualCommand = labelled ? '' : command;
    final reqId = (requestId ?? '').trim();
    final matching =
        reqId.isNotEmpty &&
        (details?.requestId == null ||
            details!.requestId!.isEmpty ||
            details.requestId == reqId) &&
        (details?.promptId == null ||
            details!.promptId!.isEmpty ||
            details.promptId == reqId);
    final reviewable =
        matching &&
        (actualCommand.isNotEmpty || (labelled && description.isNotEmpty));
    return RoomApprovalPreview(
      actualCommand: actualCommand,
      description: description,
      reviewable: reviewable,
    );
  }

  factory RoomPendingAction.fromJson(Map raw) => RoomPendingAction(
    kind: raw['kind'] as String? ?? '',
    memberId: raw['member_id'] as String? ?? '',
    taskId: raw['task_id'] as String? ?? '',
    executionGeneration: (raw['execution_generation'] as num?)?.toInt() ?? 0,
    requestId: raw['request_id'] is String ? raw['request_id'] as String : null,
    approval: raw['approval'] is Map
        ? RoomPendingApproval.fromJson(raw['approval'] as Map)
        : null,
  );
}

final class RoomMemberActivity {
  const RoomMemberActivity({
    required this.memberId,
    required this.status,
    this.taskId,
    this.executionGeneration,
    this.threadId,
    this.roundIndex,
    this.startedAt,
    this.tool,
    this.progressAt,
    this.sessionReference,
  });

  final String memberId;
  final String status;
  final String? taskId;
  final int? executionGeneration;
  final String? threadId;
  final int? roundIndex;
  final double? startedAt;
  final String? tool;
  final double? progressAt;
  final RoomMemberSessionReference? sessionReference;

  factory RoomMemberActivity.fromJson(Map raw) => RoomMemberActivity(
    sessionReference: RoomMemberSessionReference.parse(raw),
    memberId: raw['member_id'] as String? ?? '',
    status: raw['status'] as String? ?? '',
    taskId: _roomReferenceToken(raw['task_id'], max: 512),
    executionGeneration:
        raw['execution_generation'] is int &&
            (raw['execution_generation'] as int) >= 1
        ? raw['execution_generation'] as int
        : null,
    threadId: raw['thread_id'] as String?,
    roundIndex: (raw['round_index'] as num?)?.toInt(),
    startedAt: (raw['started_at'] as num?)?.toDouble(),
    tool: raw['tool'] as String?,
    progressAt: (raw['progress_at'] as num?)?.toDouble(),
  );
}

final class RoomTaskReceipt {
  const RoomTaskReceipt({
    required this.roomId,
    required this.taskId,
    this.threadId = '',
    this.turnId = '',
    this.status = '',
    this.executionGeneration = 0,
    this.cancelGeneration = 0,
  });

  final String roomId;
  final String taskId;
  final String threadId;
  final String turnId;
  final String status;
  final int executionGeneration;
  final int cancelGeneration;

  factory RoomTaskReceipt.fromJson(Map raw) => RoomTaskReceipt(
    roomId: raw['room_id'] as String? ?? '',
    taskId: raw['task_id'] as String? ?? '',
    threadId: raw['thread_id'] as String? ?? '',
    turnId: raw['turn_id'] as String? ?? '',
    status: raw['status'] as String? ?? '',
    executionGeneration: (raw['execution_generation'] as num?)?.toInt() ?? 0,
    cancelGeneration: (raw['cancel_generation'] as num?)?.toInt() ?? 0,
  );
}

/// One uploaded or committed room attachment
/// (`tui_gateway/contracts/canonical.py:654-688`).
final class RoomAttachment {
  const RoomAttachment({
    required this.attachmentId,
    required this.kind,
    required this.name,
    required this.size,
    required this.mime,
    this.sha256 = '',
    this.state = '',
    this.createdAt,
    this.idempotent = false,
    this.eventId,
  });

  final String attachmentId;
  final String kind;
  final String name;
  final int size;
  final String mime;
  final String sha256;
  final String state;
  final double? createdAt;
  final bool idempotent;
  final String? eventId;

  /// Exact manifest shape accepted by `groups.send` (`payload.attachments`).
  Map<String, dynamic> toSendManifest() => {
    'attachment_id': attachmentId,
    'kind': kind,
    'name': name,
    'mime': mime,
    'size': size,
  };

  factory RoomAttachment.fromJson(Map raw, {String? fallbackEventId}) {
    final attachmentId = raw['attachment_id'];
    final name = raw['name'];
    if (attachmentId is! String ||
        attachmentId.isEmpty ||
        name is! String ||
        name.isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    return RoomAttachment(
      attachmentId: attachmentId,
      kind: raw['kind'] as String? ?? 'file',
      name: name,
      size: (raw['size'] as num?)?.toInt() ?? 0,
      mime: raw['mime'] as String? ?? 'application/octet-stream',
      sha256: raw['sha256'] as String? ?? '',
      state: raw['state'] as String? ?? '',
      createdAt: (raw['created_at'] as num?)?.toDouble(),
      idempotent: raw['idempotent'] == true,
      eventId: (raw['event_id'] as String?) ?? fallbackEventId,
    );
  }
}

final class RoomAttachmentBytes {
  const RoomAttachmentBytes({required this.attachment, required this.bytes});

  final RoomAttachment attachment;
  final Uint8List bytes;

  factory RoomAttachmentBytes.fromJson(Map raw) {
    final dataBase64 = raw['data_base64'];
    if (dataBase64 is! String) _fail(WorkspaceFailure.invalid);
    return RoomAttachmentBytes(
      attachment: RoomAttachment.fromJson(raw),
      bytes: base64Decode(dataBase64),
    );
  }
}

/// Computed state for a `room.activity` (`status == 'bounded'`) pause event
/// (`apps/desktop/src/plugins/hermes-bots/canonical-group-routed.tsx:47-129`).
final class PausedRoomDiscussion {
  const PausedRoomDiscussion({required this.count, required this.actionable});

  final int count;
  final bool actionable;
}

/// Computes which `room.activity` bounded pause events in [events] remain
/// actionable for `groups.continue` given [maxContinues].
Map<int, PausedRoomDiscussion> pausedRoomDiscussions(
  List<RoomLogEvent> events,
  int maxContinues,
) {
  final ordered = [...events]..sort((a, b) => a.seq.compareTo(b.seq));
  final said = <String, int>{};
  final grants = <String, int>{};
  final counts = <int, int>{};

  for (final event in ordered) {
    final discussion = event.discussionEventId;
    if (discussion.isEmpty) continue;
    if (event.kind == 'message.member') {
      said[discussion] = (said[discussion] ?? 0) + 1;
    } else if (event.isContinued) {
      grants[discussion] = (grants[discussion] ?? 0) + 1;
    }
    if (event.isBoundedActivity) {
      counts[event.seq] = said[discussion] ?? 0;
    }
  }

  final moved = <int>{};
  final laterDiscussions = <String>{};
  final laterThreads = <String>{};
  var laterStop = false;
  for (var i = ordered.length - 1; i >= 0; i--) {
    final event = ordered[i];
    final discussion = event.discussionEventId;
    final thread = event.threadId;
    if (event.isBoundedActivity &&
        (laterStop ||
            laterDiscussions.contains(discussion) ||
            (thread.isNotEmpty && laterThreads.contains(thread)))) {
      moved.add(event.seq);
    }
    if (event.kind == 'room.stop_requested') laterStop = true;
    if (discussion.isNotEmpty &&
        (event.isContinued || event.isBoundedActivity)) {
      laterDiscussions.add(discussion);
    }
    if (event.kind == 'message.user' && thread.isNotEmpty) {
      laterThreads.add(thread);
    }
  }

  var lastFence = 0;
  final sourceSeq = <String, int>{};
  final lastUserInThread = <String, int>{};
  for (final event in ordered) {
    if (event.kind == 'room.stop_requested' ||
        event.kind == 'room.members_changed') {
      if (event.seq > lastFence) lastFence = event.seq;
    }
    if (event.kind == 'message.user') {
      if (event.eventId.isNotEmpty) sourceSeq[event.eventId] = event.seq;
      if (event.threadId.isNotEmpty) {
        lastUserInThread[event.threadId] = event.seq;
      }
    }
  }

  final result = <int, PausedRoomDiscussion>{};
  for (final event in ordered) {
    if (!event.isBoundedActivity) continue;
    final discussion = event.discussionEventId;
    final source = sourceSeq[discussion] ?? event.seq;
    final thread = event.threadId;
    final fenced =
        lastFence > source ||
        (thread.isNotEmpty && (lastUserInThread[thread] ?? 0) > source);
    result[event.seq] = PausedRoomDiscussion(
      count: counts[event.seq] ?? 0,
      actionable:
          discussion.isNotEmpty &&
          !fenced &&
          !moved.contains(event.seq) &&
          (grants[discussion] ?? 0) < maxContinues,
    );
  }
  return Map.unmodifiable(result);
}

/// One peer route row in `RoomDriverStatus.peer_routes`
/// (`tui_gateway/contracts/groups_bot_relay.py:222-226`).
final class PeerRouteStatus {
  const PeerRouteStatus({
    required this.roomId,
    required this.memberId,
    required this.status,
  });

  final String roomId;
  final String memberId;
  final String status;

  factory PeerRouteStatus.fromJson(Map raw) => PeerRouteStatus(
    roomId: raw['room_id'] as String? ?? '',
    memberId: raw['member_id'] as String? ?? '',
    status: raw['status'] as String? ?? '',
  );
}

final class RoomDriverStatus {
  const RoomDriverStatus({
    this.running = false,
    this.working = false,
    this.blocked = false,
    this.counts = const {},
    this.pendingActions = const [],
    this.memberActivity = const [],
    this.memberActivityAvailable = true,
    this.peerRoutes = const [],
    this.lastError,
    this.maxRounds,
    this.maxMessages,
    this.observation,
    this.maxContinues,
    this.routingModes,
  });

  final bool running;
  final bool working;
  final bool blocked;
  final Map<String, int> counts;
  final List<RoomPendingAction> pendingActions;
  final List<RoomMemberActivity> memberActivity;
  final bool memberActivityAvailable;
  final List<PeerRouteStatus> peerRoutes;
  final String? lastError;
  final int? maxRounds;
  final int? maxMessages;
  final RoomDiscussionObservation? observation;
  final int? maxContinues;
  final List<String>? routingModes;

  bool get hasPendingApproval =>
      pendingActions.any((action) => action.kind == 'approval');

  factory RoomDriverStatus.fromJson(Map raw) {
    final counts = <String, int>{};
    final rawCounts = raw['counts'];
    if (rawCounts is Map) {
      for (final entry in rawCounts.entries) {
        if (entry.key is String && entry.value is num) {
          counts[entry.key as String] = (entry.value as num).toInt();
        }
      }
    }
    return RoomDriverStatus(
      running: raw['running'] == true,
      working: raw['working'] == true,
      blocked: raw['blocked'] == true,
      counts: Map.unmodifiable(counts),
      pendingActions: raw['pending_actions'] is List
          ? List<RoomPendingAction>.unmodifiable([
              for (final item in raw['pending_actions'] as List)
                if (item is Map) RoomPendingAction.fromJson(item),
            ])
          : const [],
      memberActivityAvailable: raw['member_activity'] is List,
      memberActivity: raw['member_activity'] is List
          ? List<RoomMemberActivity>.unmodifiable([
              for (final item in raw['member_activity'] as List)
                if (item is Map) RoomMemberActivity.fromJson(item),
            ])
          : const [],
      peerRoutes: raw['peer_routes'] is List
          ? List<PeerRouteStatus>.unmodifiable([
              for (final item in raw['peer_routes'] as List)
                if (item is Map) PeerRouteStatus.fromJson(item),
            ])
          : const [],
      lastError: raw['last_error'] as String?,
      maxRounds: (raw['max_rounds'] as num?)?.toInt(),
      maxMessages:
          raw['max_messages'] is int && (raw['max_messages'] as int) > 0
          ? raw['max_messages'] as int
          : null,
      observation: RoomDiscussionObservation.parse(raw['observation']),
      maxContinues: (raw['max_continues'] as num?)?.toInt(),
      routingModes: raw['routing_modes'] is List
          ? List<String>.unmodifiable(
              (raw['routing_modes'] as List).whereType<String>(),
            )
          : null,
    );
  }
}

final class RoomTombstone {
  const RoomTombstone({
    required this.roomId,
    required this.disbandedAt,
    this.idempotent = false,
    this.historyExpired,
  });

  final String roomId;
  final double disbandedAt;
  final bool idempotent;
  final bool? historyExpired;

  factory RoomTombstone.fromJson(Map raw) {
    final roomId = raw['room_id'];
    if (roomId is! String || roomId.isEmpty) _fail(WorkspaceFailure.invalid);
    return RoomTombstone(
      roomId: roomId,
      disbandedAt: (raw['disbanded_at'] as num?)?.toDouble() ?? 0,
      idempotent: raw['idempotent'] == true,
      historyExpired: raw['history_expired'] is bool
          ? raw['history_expired'] as bool
          : null,
    );
  }
}

final class RoomContext {
  const RoomContext({
    this.purpose = '',
    this.notes = '',
    this.routing = 'everyone',
    this.leadMemberId = '',
  });

  final String purpose;
  final String notes;
  final String routing;
  final String leadMemberId;

  factory RoomContext.fromJson(Map raw) => RoomContext(
    purpose: raw['purpose'] as String? ?? '',
    notes: raw['notes'] as String? ?? '',
    routing: raw['routing'] as String? ?? 'everyone',
    leadMemberId: raw['lead_member_id'] as String? ?? '',
  );
}

final class RoomReadResult {
  const RoomReadResult({
    required this.room,
    this.driverStatus,
    this.context,
    this.changeEvents,
    this.kanbanReferences = const RoomKanbanReferences(),
  });

  final RoomSummary room;
  final RoomDriverStatus? driverStatus;
  final RoomContext? context;
  final bool? changeEvents;
  final RoomKanbanReferences kanbanReferences;

  factory RoomReadResult.fromJson(Map raw) {
    final room = raw['room'];
    if (room is! Map) _fail(WorkspaceFailure.invalid);
    return RoomReadResult(
      room: RoomSummary.fromJson(room),
      kanbanReferences: RoomKanbanReferences.parse(raw),
      driverStatus: raw['driver_status'] is Map
          ? RoomDriverStatus.fromJson(raw['driver_status'] as Map)
          : null,
      context: raw['context'] is Map
          ? RoomContext.fromJson(raw['context'] as Map)
          : null,
      changeEvents: raw['change_events'] is bool
          ? raw['change_events'] as bool
          : null,
    );
  }
}

final class RoomSendResult {
  const RoomSendResult({
    required this.clientEventId,
    required this.accepted,
    this.driverStarted,
  });

  final String? clientEventId;
  final bool accepted;
  final bool? driverStarted;

  factory RoomSendResult.fromJson(Map raw) => RoomSendResult(
    clientEventId: raw['client_event_id'] as String?,
    accepted: raw['accepted'] == true,
    driverStarted: raw['driver_started'] is bool
        ? raw['driver_started'] as bool
        : null,
  );
}

final class RoomLogEvent {
  const RoomLogEvent({
    required this.seq,
    required this.eventId,
    required this.kind,
    this.actor = '',
    this.actorKind = '',
    this.actorDisplayName = '',
    this.actorProfile = '',
    this.actorConnectionId = '',
    this.payload = const {},
    this.createdAt,
  });

  final int seq;
  final String eventId;
  final String kind;
  final String actor;
  final String actorKind;
  final String actorDisplayName;
  final String actorProfile;
  final String actorConnectionId;
  final Map<String, dynamic> payload;
  final double? createdAt;

  String get text {
    final t = payload['text'];
    if (t is String && t.isNotEmpty) return t;
    final c = payload['content'];
    if (c is String && c.isNotEmpty) return c;
    return '';
  }

  String get discussionEventId => payload['discussion_event_id'] is String
      ? payload['discussion_event_id'] as String
      : '';

  String get threadId =>
      payload['thread_id'] is String ? payload['thread_id'] as String : '';

  String get status =>
      payload['status'] is String ? payload['status'] as String : '';

  bool get isBoundedActivity => kind == 'room.activity' && status == 'bounded';

  bool get isContinued => kind == 'room.continued';

  List<RoomAttachment> get attachments {
    final raw = payload['attachments'];
    if (raw is! List) return const [];
    final out = <RoomAttachment>[];
    for (final item in raw) {
      if (item is Map &&
          item['attachment_id'] is String &&
          (item['attachment_id'] as String).isNotEmpty &&
          item['name'] is String &&
          (item['name'] as String).isNotEmpty) {
        out.add(RoomAttachment.fromJson(item, fallbackEventId: eventId));
      }
    }
    return List<RoomAttachment>.unmodifiable(out);
  }

  factory RoomLogEvent.fromJson(Map raw) {
    final rawActor = raw['actor'];
    final actorMap = rawActor is Map ? rawActor : null;
    final rawPayload = raw['payload'];
    return RoomLogEvent(
      seq: (raw['seq'] as num?)?.toInt() ?? 0,
      eventId: raw['event_id'] as String? ?? '',
      kind: raw['kind'] as String? ?? '',
      actor: actorMap != null
          ? actorMap['id'] as String? ?? ''
          : rawActor as String? ?? '',
      actorKind: actorMap != null ? actorMap['kind'] as String? ?? '' : '',
      actorDisplayName: actorMap != null
          ? actorMap['display_name'] as String? ?? ''
          : '',
      actorProfile: actorMap != null
          ? actorMap['profile'] as String? ?? ''
          : '',
      actorConnectionId: actorMap != null
          ? actorMap['connection_id'] as String? ?? ''
          : '',
      payload: rawPayload is Map
          ? Map<String, dynamic>.unmodifiable(
              Map<String, dynamic>.from(rawPayload),
            )
          : const {},
      createdAt: (raw['created_at'] as num?)?.toDouble(),
    );
  }
}

final class RoomLog {
  const RoomLog({
    required this.events,
    required this.cursor,
    required this.latestSeq,
    required this.hasMore,
  });

  final List<RoomLogEvent> events;
  final int cursor;
  final int latestSeq;
  final bool hasMore;

  factory RoomLog.fromJson(Map raw) {
    final events = raw['events'];
    if (events is! List) _fail(WorkspaceFailure.invalid);
    return RoomLog(
      events: List.unmodifiable(
        events.whereType<Map>().map(RoomLogEvent.fromJson).toList(),
      ),
      cursor: (raw['cursor'] as num?)?.toInt() ?? 0,
      latestSeq: (raw['latest_seq'] as num?)?.toInt() ?? 0,
      hasMore: raw['has_more'] == true,
    );
  }
}

/// Target-issued RoomLink grant (`groups.peer.invite`,
/// `tui_gateway/contracts/groups_bot_relay.py:554-563`).
/// [toString] redacts [grant] so bearer room grants are never logged.
final class RoomPeerInvitation {
  const RoomPeerInvitation({
    required this.grant,
    required this.targetProfile,
    required this.catalog,
    required this.endpointUrl,
    required this.transportSecurity,
  });

  final String grant;
  final String targetProfile;
  final Map<String, dynamic> catalog;
  final String endpointUrl;
  final String transportSecurity;

  @override
  String toString() =>
      'RoomPeerInvitation(targetProfile: $targetProfile, endpointUrl: $endpointUrl, grant: [REDACTED])';

  factory RoomPeerInvitation.fromJson(Map raw) {
    final grant = raw['grant'];
    final targetProfile = raw['target_profile'];
    final catalog = raw['catalog'];
    final endpoint = raw['endpoint'];
    if (grant is! String ||
        grant.isEmpty ||
        targetProfile is! String ||
        targetProfile.isEmpty ||
        catalog is! Map ||
        endpoint is! Map ||
        endpoint['available'] != true ||
        endpoint['url'] is! String ||
        (endpoint['url'] as String).trim().isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    return RoomPeerInvitation(
      grant: grant,
      targetProfile: targetProfile,
      catalog: Map<String, dynamic>.unmodifiable(
        Map<String, dynamic>.from(catalog),
      ),
      endpointUrl: (endpoint['url'] as String).trim(),
      transportSecurity: endpoint['transport_security'] as String? ?? '',
    );
  }
}

/// Home registration receipt (`groups.peer.register`,
/// `tui_gateway/contracts/groups_bot_relay.py:587-596`).
final class RoomPeerRegistration {
  const RoomPeerRegistration({
    required this.registered,
    required this.mode,
    required this.transportSecurity,
    required this.targetInstallId,
    required this.targetProfile,
  });

  final bool registered;
  final String mode;
  final String transportSecurity;
  final String targetInstallId;
  final String targetProfile;

  factory RoomPeerRegistration.fromJson(Map raw) => RoomPeerRegistration(
    registered: raw['registered'] == true,
    mode: raw['mode'] as String? ?? '',
    transportSecurity: raw['transport_security'] as String? ?? '',
    targetInstallId: raw['target_install_id'] as String? ?? '',
    targetProfile: raw['target_profile'] as String? ?? '',
  );
}

/// One row of `bot_delivery.list`
/// (`tui_gateway/contracts/groups_bot_relay.py:713-744`).
final class BotDeliveryRow {
  const BotDeliveryRow({
    required this.deliveryId,
    required this.target,
    required this.targetHandle,
    required this.state,
    required this.since,
    required this.preview,
    this.waitingOn,
    this.reason,
    this.error,
  });

  final String deliveryId;
  final String target;
  final String targetHandle;
  final String state; // queued | claimed | working | waiting_on_you | failed
  final double since;
  final String preview;
  final String? waitingOn;
  final String? reason;
  final String? error;

  bool get isFailed => state == 'failed';
  bool get isUnknownOutcome => isFailed && reason == 'unknown_outcome';

  factory BotDeliveryRow.fromJson(Map raw) {
    final deliveryId = raw['delivery_id'];
    final target = raw['target'];
    final state = raw['state'];
    if (deliveryId is! String ||
        deliveryId.isEmpty ||
        target is! String ||
        target.isEmpty ||
        state is! String ||
        state.isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    return BotDeliveryRow(
      deliveryId: deliveryId,
      target: target,
      targetHandle: raw['target_handle'] as String? ?? target,
      state: state,
      since: (raw['since'] as num?)?.toDouble() ?? 0.0,
      preview: raw['preview'] as String? ?? '',
      waitingOn: raw['waiting_on'] as String?,
      reason: raw['reason'] as String?,
      error: raw['error'] as String?,
    );
  }
}

final class BotDeliveryListResult {
  const BotDeliveryListResult({required this.sender, required this.deliveries});

  final String sender;
  final List<BotDeliveryRow> deliveries;

  factory BotDeliveryListResult.fromJson(Map raw) {
    final rawDeliveries = raw['deliveries'];
    if (rawDeliveries is! List) _fail(WorkspaceFailure.invalid);
    return BotDeliveryListResult(
      sender: raw['sender'] as String? ?? '',
      deliveries: List<BotDeliveryRow>.unmodifiable([
        for (final item in rawDeliveries)
          if (item is Map) BotDeliveryRow.fromJson(item),
      ]),
    );
  }
}

/// One claimed cross-connection DM envelope (`bot_relay.outbox.drain`,
/// `tui_gateway/contracts/groups_bot_relay.py:632-650`).
final class BotRelayEnvelope {
  const BotRelayEnvelope({
    required this.id,
    required this.createdAt,
    required this.fromProfile,
    required this.fromHandle,
    required this.targetConnection,
    required this.targetProfile,
    required this.targetHandle,
    required this.message,
  });

  final String id;
  final double createdAt;
  final String fromProfile;
  final String fromHandle;
  final String targetConnection;
  final String targetProfile;
  final String targetHandle;
  final String message;

  factory BotRelayEnvelope.fromJson(Map raw) {
    final id = raw['id'];
    final targetConnection = raw['target_connection'];
    final targetProfile = raw['target_profile'];
    final message = raw['message'];
    if (id is! String ||
        id.isEmpty ||
        targetConnection is! String ||
        targetConnection.isEmpty ||
        targetProfile is! String ||
        targetProfile.isEmpty ||
        message is! String) {
      _fail(WorkspaceFailure.invalid);
    }
    return BotRelayEnvelope(
      id: id,
      createdAt: (raw['created_at'] as num?)?.toDouble() ?? 0.0,
      fromProfile: raw['from_profile'] as String? ?? '',
      fromHandle: raw['from_handle'] as String? ?? '',
      targetConnection: targetConnection,
      targetProfile: targetProfile,
      targetHandle: raw['target_handle'] as String? ?? targetProfile,
      message: message,
    );
  }
}

/// Delivery receipt from `bot_relay.deliver`
/// (`tui_gateway/contracts/groups_bot_relay.py:664-692`).
final class BotRelayDeliverReceipt {
  const BotRelayDeliverReceipt({
    required this.status,
    required this.deliveryId,
    this.profileHome = '',
    this.sessionId = '',
    this.admissionId,
    this.refused = false,
    this.message = '',
    this.reply,
    this.retryAdmissionId,
    this.error,
    this.reason,
    this.targetState,
  });

  final String status;
  final String deliveryId;
  final String profileHome;
  final String sessionId;
  final String? admissionId;
  final bool refused;
  final String message;
  final String? reply;
  final String? retryAdmissionId;
  final String? error;
  final String? reason;
  final String? targetState;

  /// Contract invariant (`groups_bot_relay.py:684-688`): a receipt names its
  /// admission, or is a terminal `failed` receipt with `refused: true`.
  bool matchesEnvelope(String expectedDeliveryId) {
    if (deliveryId != expectedDeliveryId) return false;
    final hasAdmission = admissionId != null && admissionId!.isNotEmpty;
    if (refused) return !hasAdmission && status == 'failed';
    return hasAdmission;
  }

  factory BotRelayDeliverReceipt.fromJson(Map raw) {
    final status = raw['status'];
    if (status is! String || status.isEmpty) _fail(WorkspaceFailure.invalid);
    return BotRelayDeliverReceipt(
      status: status,
      deliveryId: raw['delivery_id'] as String? ?? '',
      profileHome: raw['profile_home'] as String? ?? '',
      sessionId: raw['session_id'] as String? ?? '',
      admissionId: raw['admission_id'] as String?,
      refused: raw['refused'] == true,
      message: raw['message'] as String? ?? '',
      reply: raw['reply'] as String?,
      retryAdmissionId: raw['retry_admission_id'] as String?,
      error: raw['error'] as String?,
      reason: raw['reason'] as String?,
      targetState: raw['target_state'] as String?,
    );
  }
}

final class DisplayLease {
  const DisplayLease({
    required this.holder,
    required this.viewerHash,
    required this.since,
    required this.epoch,
    required this.reason,
  });

  final String holder; // 'agent' | 'human'
  final String? viewerHash;
  final double since;
  final int epoch;
  final String reason;

  bool get isAgent => holder == 'agent';

  factory DisplayLease.fromJson(Map raw) {
    final holder = raw['holder'];
    if (holder is! String || (holder != 'agent' && holder != 'human')) {
      _fail(WorkspaceFailure.invalid);
    }
    return DisplayLease(
      holder: holder,
      viewerHash: raw['viewer_hash'] as String?,
      since: (raw['since'] as num?)?.toDouble() ?? 0.0,
      epoch: (raw['epoch'] as num?)?.toInt() ?? 0,
      reason: raw['reason'] as String? ?? '',
    );
  }

  static DisplayLease agent() => const DisplayLease(
    holder: 'agent',
    viewerHash: null,
    since: 0,
    epoch: 0,
    reason: '',
  );
}

final class DisplayStatus {
  const DisplayStatus({
    required this.profile,
    required this.supported,
    required this.installed,
    required this.missing,
    required this.running,
    this.pid,
    this.geometry = '',
    this.placement = 'gateway',
    this.blocker,
    this.memoryAvailableMb,
    this.memoryLimitMb,
    this.imageSwitch,
    required this.lease,
    this.profileKey,
  });

  final String profile;
  final bool supported;
  final bool installed;
  final List<String> missing;
  final bool running;
  final int? pid;
  final String geometry;
  final String placement;
  final String? blocker;
  final int? memoryAvailableMb;
  final int? memoryLimitMb;
  final Map<String, dynamic>? imageSwitch;
  final DisplayLease lease;
  final String? profileKey;

  factory DisplayStatus.fromJson(Map raw) {
    final missing = raw['missing'];
    return DisplayStatus(
      profile: raw['profile'] as String? ?? '',
      supported: raw['supported'] == true,
      installed: raw['installed'] == true,
      missing: missing is List
          ? List<String>.from(missing.whereType<String>())
          : const [],
      running: raw['running'] == true,
      pid: (raw['pid'] as num?)?.toInt(),
      geometry: raw['geometry'] as String? ?? '',
      placement: raw['placement'] as String? ?? 'gateway',
      blocker: raw['blocker'] as String?,
      memoryAvailableMb: (raw['memory_available_mb'] as num?)?.toInt(),
      memoryLimitMb: (raw['memory_limit_mb'] as num?)?.toInt(),
      imageSwitch: raw['image_switch'] is Map
          ? Map<String, dynamic>.from(raw['image_switch'] as Map)
          : null,
      lease: raw['lease'] is Map
          ? DisplayLease.fromJson(raw['lease'] as Map)
          : DisplayLease.agent(),
      profileKey: raw['profile_key'] as String?,
    );
  }
}

final class DisplayObserveResult {
  const DisplayObserveResult({
    required this.status,
    required this.ticket,
    required this.path,
    required this.viewerId,
  });

  final DisplayStatus status;
  final String ticket;
  final String path;
  final String viewerId;

  factory DisplayObserveResult.fromJson(Map raw) {
    return DisplayObserveResult(
      status: DisplayStatus.fromJson(raw),
      ticket: raw['ticket'] as String? ?? '',
      path: raw['path'] as String? ?? '/api/display/ws',
      viewerId: raw['viewer_id'] as String? ?? '',
    );
  }
}

/// The gateway asking for the sudo password of a Bot Desktop install
/// (`tui_gateway/methods_display.py`, server→client request). Answered once.
final class DisplayInstallSudoRequest {
  DisplayInstallSudoRequest._(this._request);
  final GatewayServerRequest _request;

  String get id => _request.id;

  /// Sends [password] as this request's response and nowhere else.
  bool answer(String password) => _request.respond({'value': password});

  /// The empty answer the gateway reads as "skipped": the install goes on
  /// without sudo and ends with the command to run by hand.
  bool skip() => _request.respond(const {'value': ''});
}

final class DisplayThumbnail {
  const DisplayThumbnail({this.dataUrl, this.suppressed, this.bytes});

  /// The frame as the gateway sends it: a `data:image/jpeg;base64,...` URL.
  final String? dataUrl;
  final String? suppressed;

  /// The image decoded from [dataUrl], or null when there is no frame or it
  /// is not a bounded image. A `data:` URL is decoded here; no HTTP client
  /// can fetch one (dart:io refuses a URI without a host).
  final Uint8List? bytes;

  /// A thumbnail is a small JPEG; anything past this is not one.
  static const maxBytes = 4 * 1024 * 1024;

  static Uint8List? decode(String? dataUrl) {
    if (dataUrl == null ||
        !dataUrl.startsWith('data:image/') ||
        // base64 carries 3 bytes in 4 characters.
        dataUrl.length > maxBytes ~/ 3 * 4 + 128) {
      return null;
    }
    try {
      final data = UriData.parse(dataUrl);
      if (!data.mimeType.startsWith('image/')) return null;
      final bytes = data.contentAsBytes();
      return bytes.isEmpty || bytes.length > maxBytes ? null : bytes;
    } on FormatException {
      return null;
    }
  }

  factory DisplayThumbnail.fromJson(Map raw) {
    final dataUrl = raw['data_url'] as String?;
    return DisplayThumbnail(
      dataUrl: dataUrl,
      suppressed: raw['suppressed'] as String?,
      bytes: decode(dataUrl),
    );
  }
}

extension WorkspaceBots on WorkspaceTarget {
  /// Launch-home scoped JSON-RPC call (no `profile` param). Refusals are mapped
  /// through the same fences as workspace calls.
  Future<Map<String, dynamic>> _rpcLaunch(
    String method,
    Map<String, dynamic> params,
  ) => _guard(checkCurrent, () async {
    checkCurrent();
    final response = await _socket.send(method, params, includeProfile: false);
    checkCurrent();
    final error = response['error'];
    if (error != null) {
      if (error is Map && error['code'] == -32601) {
        _fail(WorkspaceFailure.unsupported);
      }
      if (error is Map && const {401, 403}.contains(error['code'])) {
        _fail(WorkspaceFailure.denied);
      }
      _fail(WorkspaceFailure.unavailable);
    }
    final result = response['result'];
    if (result is! Map<String, dynamic>) _fail(WorkspaceFailure.invalid);
    return result;
  });

  /// Target-profile scoped JSON-RPC call (profile param rewritten to the bot).
  Future<Map<String, dynamic>> _rpcBot(
    String? profile,
    String method,
    Map<String, dynamic> params,
  ) => _guard(checkCurrent, () async {
    checkCurrent();
    final response = await _socket.send(method, {
      ...params,
      'profile': ?profile,
    }, includeProfile: false);
    checkCurrent();
    final error = response['error'];
    if (error != null) {
      if (error is Map && error['code'] == -32601) {
        _fail(WorkspaceFailure.unsupported);
      }
      if (error is Map && const {401, 403}.contains(error['code'])) {
        _fail(WorkspaceFailure.denied);
      }
      _fail(WorkspaceFailure.unavailable);
    }
    final result = response['result'];
    if (result is! Map<String, dynamic>) _fail(WorkspaceFailure.invalid);
    return result;
  });

  /// Ordinary authorized read-only mount of the exact confirmed room attempt.
  /// This neither finds/creates a canonical Bot Chat nor submits a prompt.
  Future<RoomSessionReadReceipt> resumeRoomMemberSession(
    RoomMemberSessionReference reference,
  ) async {
    final raw = await _rpcBot(reference.profile, 'session.resume', {
      'session_id': reference.sessionId,
      'omit_messages': true,
      'defer_history': true,
      'source': 'desktop',
    });
    final info = raw['info'];
    if (info is! Map || _roomReferenceToken(raw['session_id']) == null) {
      _fail(WorkspaceFailure.invalid);
    }
    // This feature is gated to the canonical native contract. Require its
    // actual persisted-ID/profile proof, not legacy/title-like aliases.
    final stored = raw['stored_session_id'];
    final profile = info['profile_name'];
    if (stored != reference.sessionId || profile != reference.profile) {
      _fail(WorkspaceFailure.mismatch);
    }
    final title = info['title'];
    return RoomSessionReadReceipt(
      sessionId: reference.sessionId,
      profile: reference.profile,
      title: title is String && title.length <= 512 ? title : '',
    );
  }

  // ── Roster ─────────────────────────────────────────────────────────────

  Future<BotRoster> botRoster({bool includeSessions = true}) async {
    final raw = await _rpcLaunch('profiles.list', {
      'include_sessions': includeSessions,
    });
    return BotRoster.fromJson(raw);
  }

  // ── Profiles (New Bot, Edit Profile) ────────────────────────────────────

  /// A `profiles.*` call (`tui_gateway/methods_profiles.py`): launch-scoped
  /// like `profiles.list`, the profile named by `name`. A refusal keeps the
  /// gateway's own message so the form can show it inline.
  Future<Map<String, dynamic>> _rpcProfile(
    String method,
    Map<String, dynamic> params,
  ) => _guard(checkCurrent, () async {
    checkCurrent();
    final response = await _socket.send(method, params, includeProfile: false);
    checkCurrent();
    final error = response['error'];
    if (error != null) {
      final code = error is Map ? error['code'] : null;
      if (code == -32601) _fail(WorkspaceFailure.unsupported);
      if (const {401, 403}.contains(code)) _fail(WorkspaceFailure.denied);
      final message = error is Map ? error['message'] : null;
      if (code is int && message is String && message.trim().isNotEmpty) {
        throw BotProfileRefusal(code, message.trim());
      }
      _fail(WorkspaceFailure.unavailable);
    }
    final result = response['result'];
    if (result is! Map<String, dynamic>) _fail(WorkspaceFailure.invalid);
    return result;
  });

  /// `profiles.create`, as Desktop's New Bot sends it (create-dialog.tsx):
  /// [cloneFrom] null starts a fresh profile; [shareAuth] keeps one login
  /// pool with the default profile.
  Future<BotProfileCreated> botProfileCreate({
    required String name,
    String description = '',
    String? cloneFrom,
    bool noSkills = false,
    bool shareAuth = true,
    String? soul,
    String model = '',
    String provider = '',
  }) async {
    final raw = await _rpcProfile('profiles.create', {
      'name': name,
      'description': description,
      'clone_from': cloneFrom,
      'no_skills': noSkills,
      'share_auth': shareAuth,
      'soul': ?soul,
      if (model.trim().isNotEmpty && provider.trim().isNotEmpty) ...{
        'model': model.trim(),
        'provider': provider.trim(),
      },
    });
    final warnings = raw['warnings'];
    return BotProfileCreated(
      name: raw['name'] as String? ?? name,
      warnings: [
        if (warnings is List)
          for (final w in warnings)
            if (w is String) w,
      ],
    );
  }

  Future<BotProfileDescription> botProfileDescribe(String name) async =>
      BotProfileDescription.fromJson(
        await _rpcProfile('profiles.describe', {'name': name}),
      );

  /// `profiles.configure`: each section is independent and only the ones
  /// given are written; the lists replace what the profile had.
  Future<BotProfileConfigured> botProfileConfigure(
    String name, {
    Map<String, dynamic>? uiMeta,
    Map<String, int>? expectedRevisions,
    String? description,
    String? soul,
    String? model,
    String? provider,
    bool confirmExpensiveModel = false,
    List<String>? disabledSkills,
    List<String>? enabledToolsets,
    List<String>? enabledMcpServers,
  }) async => BotProfileConfigured.fromJson(
    await _rpcProfile('profiles.configure', {
      'name': name,
      'ui_meta': ?uiMeta,
      'ui_meta_expected_revisions': ?expectedRevisions,
      'description': ?description,
      'soul': ?soul,
      'model': ?model,
      'provider': ?provider,
      if (confirmExpensiveModel) 'confirm_expensive_model': true,
      'disabled_skills': ?disabledSkills,
      'enabled_toolsets': ?enabledToolsets,
      'enabled_mcp_servers': ?enabledMcpServers,
    }),
  );

  /// Stores (or with null, clears) the bot's avatar in the profile's asset
  /// store (`profiles.set_asset`, PNG/JPEG/WebP up to 2 MB).
  Future<void> botProfileSetAvatar(String name, String? dataUrl) =>
      _rpcProfile('profiles.set_asset', {
        'name': name,
        'asset': 'avatar',
        if (dataUrl == null) 'clear': true else 'data': dataUrl,
      });

  /// The bot's stored avatar as a data URL, or null when it has none (or it
  /// is not a bounded image).
  Future<String?> botProfileAvatarUrl(String name) async {
    final raw = await _rpcProfile('profiles.get_asset', {
      'name': name,
      'asset': 'avatar',
    });
    final data = raw['data'];
    if (raw['found'] != true || data is! String) return null;
    return DisplayThumbnail.decode(data) == null ? null : data;
  }

  /// Desktop's `saveBotMeta` server half (data.ts `persistBotMetaPatch`):
  /// re-read the bot's record, write the patch over it with the revision it
  /// read, and re-read on a conflict. Image data never rides ui_meta.
  /// Keys in [remove] are dropped from the record (Desktop's `undefined`).
  Future<BotLookSave> botSaveLook(
    String name,
    Map<String, dynamic> patch, {
    Set<String> remove = const {},
  }) async {
    final fields = Map<String, dynamic>.from(patch)
      ..remove('image')
      ..remove('pet');
    for (var attempt = 0; attempt < 3; attempt++) {
      final roster = await botRoster(includeSessions: false);
      final row = roster.find(name);
      if (row == null) return BotLookSave.failed;
      final base = Map<String, dynamic>.from(row.look)..remove('chat');
      final revision = row.lookRevision;
      final BotProfileConfigured result;
      try {
        result = await botProfileConfigure(
          name,
          uiMeta: {
            'hermes-bots': {...base, ...fields}
              ..removeWhere((key, _) => remove.contains(key)),
          },
          expectedRevisions: revision == null
              ? null
              : {'hermes-bots': revision},
        );
      } on WorkspaceException catch (e) {
        if (e.reason == WorkspaceFailure.unsupported) {
          return BotLookSave.unsupported;
        }
        rethrow;
      }
      if (result.uiMetaConflict) continue;
      final applied = result.applied['ui_meta'];
      if (applied == true) return BotLookSave.persisted;
      return applied == false ? BotLookSave.failed : BotLookSave.unsupported;
    }
    return BotLookSave.failed;
  }

  /// Writes [patch] over the agent's Ares record (`ui_meta['ares']`), with
  /// the same re-read and compare-and-set loop as [botSaveLook]. Only that
  /// key is sent, so Desktop's record is never touched.
  Future<BotLookSave> botSaveAresMeta(
    String name,
    Map<String, dynamic> patch, {
    Set<String> remove = const {},
  }) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final roster = await botRoster(includeSessions: false);
      final row = roster.find(name);
      if (row == null) return BotLookSave.failed;
      final revision = row.aresRevision;
      final BotProfileConfigured result;
      try {
        result = await botProfileConfigure(
          name,
          uiMeta: {
            'ares': {...row.aresMeta, ...patch}
              ..removeWhere((key, _) => remove.contains(key)),
          },
          expectedRevisions: revision == null ? null : {'ares': revision},
        );
      } on WorkspaceException catch (e) {
        if (e.reason == WorkspaceFailure.unsupported) {
          return BotLookSave.unsupported;
        }
        rethrow;
      }
      if (result.uiMetaConflict) continue;
      final applied = result.applied['ui_meta'];
      if (applied == true) return BotLookSave.persisted;
      return applied == false ? BotLookSave.failed : BotLookSave.unsupported;
    }
    return BotLookSave.failed;
  }

  // ── Canonical bot chat ─────────────────────────────────────────────────

  /// Fail-closed find of the canonical "Bot Chat": returns the stored session
  /// id of the first live row titled "Bot Chat", or null when the gateway
  /// confirms there is none (zero rows, not an error).
  Future<String?> findCanonicalChat(String profile) async {
    final raw = await _rpcBot(profile, 'session.list', {
      'title': botCanonicalChatTitle,
      'limit': 200,
      'include_hidden': true,
    });
    final sessions = raw['sessions'];
    if (sessions is! List) _fail(WorkspaceFailure.invalid);
    for (final row in sessions) {
      if (row is! Map) continue;
      final title = row['title'];
      if (title is String && title.trim() == botCanonicalChatTitle.trim()) {
        final id = row['id'] ?? row['session_id'];
        if (id is String && id.trim().isNotEmpty) return id.trim();
      }
    }
    return null;
  }

  /// Create the canonical "Bot Chat" chat for [profile] and title it. Used
  /// only when a find-first proves the chat absent.
  Future<CanonicalChat> createCanonicalChat(String profile) async {
    final raw = await _rpcBot(profile, 'session.create', {
      'title': botCanonicalChatTitle,
      'hidden': true,
      'follow_profile_config': true,
      'source': 'desktop',
    });
    final stored = raw['stored_session_id'] ?? raw['session_id'];
    final runtime = raw['session_id'] ?? raw['stored_session_id'];
    if (stored is! String || stored.trim().isEmpty) {
      _fail(WorkspaceFailure.unavailable);
    }
    if (runtime is String && runtime.trim().isNotEmpty && runtime != stored) {
      try {
        await _rpcBot(profile, 'session.title', {
          'session_id': runtime,
          'title': botCanonicalChatTitle,
        });
      } catch (_) {
        // Older gateways may reject the eager write; the kickoff path is not
        // part of this mint and the chat is still usable.
      }
    }
    return CanonicalChat(
      profile: profile,
      sessionId: stored.trim(),
      title: botCanonicalChatTitle,
      minted: true,
    );
  }

  /// Find-first, minting only on explicit absence. Never mints on a probe
  /// error: an unknown outcome stays unknown (no duplicate chats).
  Future<CanonicalChat> resolveCanonicalChat(String profile) async {
    final found = await findCanonicalChat(profile);
    if (found != null) {
      return CanonicalChat(
        profile: profile,
        sessionId: found,
        title: botCanonicalChatTitle,
        minted: false,
      );
    }
    return createCanonicalChat(profile);
  }

  // ── Routines (per-bot cron) ─────────────────────────────────────────────

  Future<({List<RoutineJob> jobs, String? scoped})> botRoutines(
    String profile,
  ) async {
    final raw = await _rpcBot(profile, 'cron.manage', {
      'action': 'list',
      'include_disabled': true,
    });
    final jobs = raw['jobs'];
    final scoped = raw['scoped'] as String?;
    if (jobs is! List) _fail(WorkspaceFailure.invalid);
    final List<RoutineJob> parsed = <RoutineJob>[
      for (final item in jobs)
        if (item is Map) RoutineJob.fromJson(item),
    ];
    return (jobs: List<RoutineJob>.unmodifiable(parsed), scoped: scoped);
  }

  /// Force-pauses legacy delegated routines on load and returns the cleaned list.
  Future<({List<RoutineJob> jobs, String? scoped})> botRoutinesWithLegacyPause(
    String profile,
  ) async {
    final raw = await botRoutines(profile);
    final pausedIds = <String>{};
    await Future.wait([
      for (final job in raw.jobs)
        if (job.isLegacyDelegated && job.enabled)
          () async {
            try {
              await _rpcBot(profile, 'cron.manage', {
                'action': 'pause',
                'name': job.jobId,
              });
              pausedIds.add(job.jobId);
            } catch (_) {
              // Each pause swallows its own error; the next poll retries.
            }
          }(),
    ]);
    if (pausedIds.isEmpty) return raw;
    final List<RoutineJob> jobs = [
      for (final job in raw.jobs)
        if (pausedIds.contains(job.jobId))
          RoutineJob(
            jobId: job.jobId,
            name: job.name,
            schedule: job.schedule,
            nextRunAt: job.nextRunAt,
            lastRunAt: job.lastRunAt,
            lastStatus: job.lastStatus,
            lastError: job.lastError,
            enabled: false,
            state: 'paused',
            repeat: job.repeat,
            promptPreview: job.promptPreview,
            deliver: job.deliver,
          )
        else
          job,
    ];
    return (jobs: List<RoutineJob>.unmodifiable(jobs), scoped: raw.scoped);
  }

  Future<RoutineJob> botRoutineAdd({
    required String profile,
    required String title,
    required String schedule,
    required String instruction,

    /// How many runs before the gateway retires the job (`cronjob_tools.py`:
    /// "Optional repeat count"). Null sends nothing: a recurring schedule
    /// then runs forever, a one-shot runs once.
    int? repeat,

    /// Each run continues from the previous run's session.
    bool continuity = false,

    /// Posts each run's output into the bot's own Bot Chat (one agent turn
    /// per run). Off leaves the output in the run's own history.
    bool deliverToBotChat = false,
  }) async {
    final bot = profile;
    final raw = await _rpcBot(profile, 'cron.manage', {
      'action': 'add',
      'name': '[bot:$bot] $title',
      'schedule': schedule,
      'prompt': instruction,
      if (repeat != null && repeat > 0) 'repeat': repeat,
      if (continuity) 'continuity': true,
      if (deliverToBotChat) 'deliver': 'bot-chat',
    });
    final job = raw['job'] ?? raw['job_id'];
    if (job is Map) return RoutineJob.fromJson(job);
    if (job is String) {
      // The gateway created the job but returned only an id; resolve it.
      final listed = await botRoutines(profile);
      for (final j in listed.jobs) {
        if (j.jobId == job || job == j.name) return j;
      }
      return RoutineJob(
        jobId: job,
        name: '[bot:$bot] $title',
        schedule: schedule,
      );
    }
    final jobId = raw['job_id'] ?? raw['id'];
    if (jobId is String && jobId.isNotEmpty) {
      return RoutineJob(
        jobId: jobId,
        name: '[bot:$bot] $title',
        schedule: schedule,
      );
    }
    _fail(WorkspaceFailure.invalid);
  }

  Future<void> botRoutinePause(String profile, String jobId) => _guard(
    checkCurrent,
    () async {
      await _rpcBot(profile, 'cron.manage', {'action': 'pause', 'name': jobId});
    },
  );

  Future<void> botRoutineResume(String profile, String jobId) =>
      _guard(checkCurrent, () async {
        await _rpcBot(profile, 'cron.manage', {
          'action': 'resume',
          'name': jobId,
        });
      });

  Future<void> botRoutineRemove(String profile, String jobId) =>
      _guard(checkCurrent, () async {
        await _rpcBot(profile, 'cron.manage', {
          'action': 'remove',
          'name': jobId,
        });
      });

  // ── Multi-bot rooms ──────────────────────────────────────────────────────

  /// Launch-home scoped `groups.*` RPC that preserves the gateway's own
  /// refusal text and optional `data.reason` in [RoomRefusal].
  Future<Map<String, dynamic>> _rpcRoom(
    String method,
    Map<String, dynamic> params, {
    bool safeSend = false,
  }) async {
    final roomId = params['room_id'];
    final routed =
        roomId is String &&
        roomId.isNotEmpty &&
        !params.containsKey('profile') &&
        method != 'groups.create';
    final asked = routed ? _roomHomes[_owner]?.byRoom[roomId] : null;
    try {
      return await _rpcRoomOnce(method, params, safeSend: safeSend);
    } on RoomRefusal catch (e) {
      // The gateway asked does not hold this group. It may belong to another
      // profile that this connection has not read yet (a notification opens a
      // group on a new connection) or has moved since: look once, and ask
      // again only when the owner turns out to be a different one.
      if (!routed || !e.roomMissing) rethrow;
      final String? found;
      try {
        found = await _locateRoom(roomId);
      } catch (_) {
        throw e;
      }
      if (found == asked) rethrow;
      return _rpcRoomOnce(method, params, safeSend: safeSend);
    }
  }

  /// The profile that owns [roomId] after a fresh look at every profile, or
  /// null for the launch home. Looks at most once per [roomLocateMinGap].
  Future<String?> _locateRoom(String roomId) async {
    final homes = _roomHomes[_owner] ??= _RoomHomes();
    final last = homes.located;
    if (last == null || DateTime.now().difference(last) >= roomLocateMinGap) {
      homes.located = DateTime.now();
      final roster = await botRoster(includeSessions: false);
      await roomListElsewhere(
        roster.profiles.map((bot) => bot.name),
        home: const [],
        force: true,
      );
    } else {
      await homes.reading;
    }
    return homes.byRoom[roomId];
  }

  static bool _saysRoomMissing(Object? message, String? reason) =>
      reason == 'room_not_found' ||
      (message is String &&
          (message == 'room_not_found' ||
              message.toLowerCase().contains('room not found')));

  Future<Map<String, dynamic>> _rpcRoomOnce(
    String method,
    Map<String, dynamic> params, {
    bool safeSend = false,
  }) => _guard(checkCurrent, () async {
    checkCurrent();
    final homes = _roomHomes[_owner];
    final roomId = params['room_id'];
    final home = roomId is String && !params.containsKey('profile')
        ? homes?.byRoom[roomId]
        : null;
    final changing = _roomListChanging.contains(method);
    void changed() {
      final now = _roomHomes[_owner];
      if (now == null) return;
      now
        ..epoch += 1
        ..read = null;
    }

    // Before and after: a read that started on either side of the change
    // must not be kept as the current list.
    if (changing) changed();
    final Map<String, dynamic> response;
    try {
      response = await _socket.send(method, {
        ...params,
        'profile': ?home,
      }, includeProfile: false);
    } finally {
      if (changing) changed();
    }
    checkCurrent();
    final error = response['error'];
    if (error != null) {
      final code = error is Map ? error['code'] : null;
      if (!safeSend && code == -32601) _fail(WorkspaceFailure.unsupported);
      if (!safeSend && const {401, 403}.contains(code)) {
        _fail(WorkspaceFailure.denied);
      }
      final message = error is Map ? error['message'] : null;
      final data = error is Map ? error['data'] : null;
      final reasonCode = data is Map && data['reason'] is String
          ? data['reason'] as String
          : null;
      if (safeSend) {
        final safeCode = code is int ? code : 0;
        const safeReasons = {
          'runtime_coordination_required',
          'permission_denied',
          'profile_mismatch',
          'pending_approval',
          'room_approval_pending',
          'room_not_found',
          'invalid_params',
          'room_disbanded',
          'room_membership_conflict',
        };
        final safeReason = safeReasons.contains(reasonCode)
            ? reasonCode
            : (safeReasons.contains(message) ? message as String : null);
        throw RoomRefusal(
          safeCode,
          RoomRefusal.sendExplanation(safeCode, safeReason),
          reasonCode: safeReason,
          admitted: data is Map && data['admitted'] is bool
              ? data['admitted'] as bool
              : null,
          roomMissing: _saysRoomMissing(message, reasonCode),
        );
      }
      final detail = data is Map && data['detail'] is String
          ? data['detail'] as String
          : null;
      if (code is int && message is String && message.trim().isNotEmpty) {
        throw RoomRefusal(
          code,
          message.trim(),
          reasonCode: reasonCode,
          detail: detail,
          roomMissing: _saysRoomMissing(message, reasonCode),
        );
      }
      _fail(WorkspaceFailure.unavailable);
    }
    final result = response['result'];
    if (result is! Map<String, dynamic>) _fail(WorkspaceFailure.invalid);
    return result;
  });

  /// `bot_relay.*` / `bot_delivery.*` RPC preserving typed `data.reason`.
  Future<Map<String, dynamic>> _rpcRelay(
    String? profile,
    String method,
    Map<String, dynamic> params,
  ) => _guard(checkCurrent, () async {
    checkCurrent();
    final response = await _socket.send(method, {
      ...params,
      if (profile != null && profile.isNotEmpty) 'profile': profile,
    }, includeProfile: false);
    checkCurrent();
    final error = response['error'];
    if (error != null) {
      final code = error is Map ? error['code'] : null;
      if (code == -32601) _fail(WorkspaceFailure.unsupported);
      if (const {401, 403}.contains(code)) _fail(WorkspaceFailure.denied);
      final message = error is Map ? error['message'] : null;
      final data = error is Map ? error['data'] : null;
      final reasonCode = data is Map && data['reason'] is String
          ? data['reason'] as String
          : null;
      if (code is int && message is String && message.trim().isNotEmpty) {
        throw BotRelayRefusal(code, message.trim(), reasonCode: reasonCode);
      }
      _fail(WorkspaceFailure.unavailable);
    }
    final result = response['result'];
    if (result is! Map<String, dynamic>) _fail(WorkspaceFailure.invalid);
    return result;
  });

  static List<Map<String, dynamic>> _encodeRoomMembers(
    List<RoomMember> members,
  ) => [
    for (final m in members)
      {
        'member_id': m.memberId,
        'profile': m.profile,
        if (m.handle.isNotEmpty) 'handle': m.handle,
        if (m.displayName.isNotEmpty) 'display_name': m.displayName,
        'target': ?m.target,
      },
  ];

  static const _roomListChanging = {
    'groups.create',
    'groups.disband',
    'groups.rename',
    'groups.members.update',
  };

  /// The protocol of the launch home, of [profile], or of the gateway that
  /// owns [roomId] when another profile on this server holds that group.
  Future<RoomCapabilities> roomCapabilities({
    String? profile,
    String? roomId,
  }) async {
    final home = profile != null && profile.isNotEmpty
        ? profile
        : _roomHomes[_owner]?.byRoom[roomId];
    final raw = await _rpcRoom('groups.capabilities', {'profile': ?home});
    return RoomCapabilities.fromJson(raw);
  }

  /// The profile whose gateway owns [roomId] as last read on this connection,
  /// or null when it is a launch-home group (or not known to be elsewhere).
  String? roomHome(String roomId) => _roomHomes[_owner]?.byRoom[roomId];

  /// The launch home's groups, every page (the gateway pages at [limit]).
  Future<List<RoomSummary>> roomList({
    bool includeDisbanded = false,
    int limit = 50,
    int offset = 0,
  }) async {
    final all = await _roomPages(
      includeDisbanded: includeDisbanded,
      limit: limit,
      offset: offset,
    );
    if (all == null) _fail(WorkspaceFailure.invalid);
    return all;
  }

  /// Every page of one gateway's groups: the launch home, or [profile]. Null
  /// when a page is not a list. Stops at [roomListMaxRooms] groups, at
  /// [roomListMaxPages] pages, and at a page that adds no new group, so a
  /// gateway that keeps returning a larger offset cannot hold the read open.
  Future<List<RoomSummary>?> _roomPages({
    String? profile,
    bool includeDisbanded = false,
    int limit = 50,
    int offset = 0,
  }) async {
    final all = <RoomSummary>[];
    final seen = <String>{};
    var at = offset;
    for (var page = 0; page < roomListMaxPages; page++) {
      final raw = await _rpcRoom('groups.list', {
        'include_disbanded': includeDisbanded,
        'limit': limit,
        'offset': at,
        'profile': ?profile,
      });
      final rooms = raw['rooms'];
      if (rooms is! List) return null;
      var added = 0;
      for (final room in rooms) {
        if (room is! Map || room['room_id'] is! String) continue;
        final summary = RoomSummary.fromJson(room);
        if (seen.add(summary.roomId)) {
          all.add(summary);
          added++;
        }
      }
      final next = raw['next_offset'];
      if (next is! int ||
          next <= at ||
          added == 0 ||
          all.length >= roomListMaxRooms) {
        break;
      }
      at = next;
    }
    return List.unmodifiable(all);
  }

  /// [home] followed by the groups other profiles own, as last read on this
  /// connection, newest change first. Synchronous, so a list refresh can keep
  /// showing them while [roomListElsewhere] reads again.
  List<RoomSummary> roomsWithElsewhere(List<RoomSummary> home) {
    final known = {for (final room in home) room.roomId};
    final more = [
      for (final room in _roomHomes[_owner]?.elsewhere ?? const <RoomSummary>[])
        if (!known.contains(room.roomId)) room,
    ];
    if (more.isEmpty) return home;
    final all = [...home, ...more];
    // Stable: the gateway's own order is kept among equal times.
    final order = {for (var i = 0; i < all.length; i++) all[i].roomId: i};
    all.sort((a, b) {
      final byTime = (b.updatedAt ?? 0).compareTo(a.updatedAt ?? 0);
      return byTime != 0
          ? byTime
          : order[a.roomId]!.compareTo(order[b.roomId]!);
    });
    return List.unmodifiable(all);
  }

  /// Reads the groups that [profiles] own on this server and returns [home]
  /// with them ([roomsWithElsewhere]). A profile that cannot answer (no
  /// gateway, an older server, a refusal) adds nothing; it never fails the
  /// list. A group the launch home already lists stays a launch-home group.
  Future<List<RoomSummary>> roomListElsewhere(
    Iterable<String> profiles, {
    required List<RoomSummary> home,
    bool force = false,
  }) async {
    checkCurrent();
    final names = {
      for (final profile in profiles)
        if (profile.trim().isNotEmpty) profile.trim(),
    }.toList()..sort();
    if (names.length > roomsElsewhereMaxProfiles) {
      names.length = roomsElsewhereMaxProfiles;
    }
    final homes = _roomHomes[_owner] ??= _RoomHomes();
    final key = names.join('\n');
    if (names.isEmpty) {
      // No other profile is left: nothing may stay routed to one.
      homes
        ..epoch += 1
        ..elsewhere = const []
        ..profilesKey = key
        ..read = DateTime.now()
        ..byRoom.clear()
        ..byProfile.clear();
      return roomsWithElsewhere(home);
    }
    final read = homes.read;
    final fresh =
        !force &&
        read != null &&
        homes.profilesKey == key &&
        DateTime.now().difference(read) < roomsElsewhereMaxAge;
    if (!fresh) {
      final joined = homes.reading;
      if (!force && joined != null && homes.readingKey == key) {
        // The same read is already on its way: use its answer.
        await joined;
        checkCurrent();
      } else {
        late final Future<void> flight;
        flight = _readRoomsElsewhere(homes, names, key).whenComplete(() {
          if (identical(homes.reading, flight)) homes.reading = null;
        });
        homes
          ..reading = flight
          ..readingKey = key;
        await flight;
      }
    }
    // The launch home's own answer wins: an older server ignores `profile`
    // and repeats the launch-home list for every name.
    for (final room in home) {
      homes.byRoom.remove(room.roomId);
    }
    return roomsWithElsewhere(home);
  }

  Future<void> _readRoomsElsewhere(
    _RoomHomes homes,
    List<String> names,
    String key,
  ) async {
    final epoch = ++homes.epoch;
    final pages = await Future.wait([
      for (final name in names) _roomListOf(name),
    ], eagerError: true);
    checkCurrent();
    // A change to the list, or a later read, started since: that one decides.
    if (epoch != homes.epoch) return;
    final found = <String, String>{};
    final rooms = <RoomSummary>[];
    final kept = <String, List<RoomSummary>>{};
    var failed = false;
    for (var i = 0; i < names.length; i++) {
      // A profile that could not answer this time keeps what it last listed:
      // its groups stay on screen and stay routed to it.
      final answered = pages[i];
      final page = answered ?? homes.byProfile[names[i]];
      if (answered == null) failed = true;
      if (page == null) continue;
      kept[names[i]] = page;
      for (final room in page) {
        if (found.containsKey(room.roomId)) continue;
        found[room.roomId] = names[i];
        rooms.add(room);
      }
    }
    final now = DateTime.now();
    homes
      ..elsewhere = List.unmodifiable(rooms)
      ..profilesKey = key
      ..read = failed
          ? now.subtract(roomsElsewhereMaxAge - roomsElsewhereRetryAge)
          : now
      ..byRoom.clear()
      ..byRoom.addAll(found)
      ..byProfile.clear()
      ..byProfile.addAll(kept);
  }

  /// [profile]'s groups, every page, or null when it could not answer in
  /// [roomsElsewhereTimeout] (no gateway, an older server, a refusal).
  Future<List<RoomSummary>?> _roomListOf(String profile) async {
    try {
      return await _roomPages(
        profile: profile,
        limit: 100,
      ).timeout(roomsElsewhereTimeout);
    } on WorkspaceException catch (e) {
      if (e.reason == WorkspaceFailure.stale ||
          e.reason == WorkspaceFailure.mismatch) {
        rethrow;
      }
      return null;
    } catch (_) {
      // A timeout or a transport error for one profile.
      return null;
    }
  }

  Future<RoomReadResult> roomState(
    String roomId, {
    bool includeDisbanded = false,
  }) async {
    final raw = await _rpcRoom('groups.state', {
      'room_id': roomId,
      if (includeDisbanded) 'include_disbanded': true,
    });
    final state = RoomReadResult.fromJson(raw);
    if (state.room.roomId != roomId) _fail(WorkspaceFailure.mismatch);
    return state;
  }

  Future<RoomSummary> roomCreate({
    required String roomId,
    required String name,
    required List<RoomMember> members,
  }) async {
    final raw = await _rpcRoom('groups.create', {
      'room_id': roomId,
      'name': name,
      'members': _encodeRoomMembers(members),
    });
    final room = raw['room'];
    if (room is! Map) _fail(WorkspaceFailure.invalid);
    return RoomSummary.fromJson(room);
  }

  Future<RoomSummary> roomRename(
    String roomId,
    String eventId,
    String name,
  ) async {
    final raw = await _rpcRoom('groups.rename', {
      'room_id': roomId,
      'event_id': eventId,
      'name': name,
    });
    final room = raw['room'];
    if (room is! Map) _fail(WorkspaceFailure.invalid);
    return RoomSummary.fromJson(room);
  }

  Future<RoomSummary> roomMembersUpdate(
    String roomId, {
    required String eventId,
    required int expectedRevision,
    required List<RoomMember> members,
  }) async {
    final raw = await _rpcRoom('groups.members.update', {
      'room_id': roomId,
      'event_id': eventId,
      'expected_revision': expectedRevision,
      'members': _encodeRoomMembers(members),
    });
    final room = raw['room'];
    if (room is! Map) _fail(WorkspaceFailure.invalid);
    return RoomSummary.fromJson(room);
  }

  Future<RoomSendResult> roomSend(
    String roomId,
    Map<String, dynamic> payload, {
    String? eventId,
  }) async {
    // The gateway validates the Discussion payload before admitting an event.
    // Match Desktop's freshEntry: new threads use the stable retry/event ID;
    // an explicit reply keeps its existing thread. Never mutate the draft map.
    final clientEventId = eventId ?? const Uuid().v4();
    final wirePayload = <String, dynamic>{
      ...payload,
      'thread_id': payload['thread_id'] ?? clientEventId,
    };
    final raw = await _rpcRoom('groups.send', {
      'room_id': roomId,
      'event_id': clientEventId,
      'payload': wirePayload,
    }, safeSend: true);
    final result = RoomSendResult.fromJson(raw);
    if (!result.accepted || result.clientEventId != clientEventId) {
      _fail(WorkspaceFailure.invalid);
    }
    return result;
  }

  Future<RoomContext> roomContext(
    String roomId, {
    required String eventId,
    required String purpose,
    required String notes,
    String routing = 'everyone',
    String leadMemberId = '',
  }) async {
    final raw = await _rpcRoom('groups.context', {
      'room_id': roomId,
      'event_id': eventId,
      'purpose': purpose,
      'notes': notes,
      'routing': routing,
      if (leadMemberId.isNotEmpty) 'lead_member_id': leadMemberId,
    });
    final context = raw['context'];
    if (context is! Map) _fail(WorkspaceFailure.invalid);
    return RoomContext.fromJson(context);
  }

  Future<RoomLog> roomLog(
    String roomId, {
    int? sinceSeq,
    int limit = 100,
  }) async {
    final raw = await _rpcRoom('groups.log', {
      'room_id': roomId,
      'since_seq': ?sinceSeq,
      'limit': limit,
    });
    return RoomLog.fromJson(raw);
  }

  Future<int> roomStop(String roomId, {String? cancelId}) async {
    final raw = await _rpcRoom('groups.stop', {
      'room_id': roomId,
      'cancel_id': ?cancelId,
    });
    return (raw['cancelled'] as num?)?.toInt() ?? 0;
  }

  /// Resolves one pending room approval (`groups.approve`,
  /// `tui_gateway/contracts/groups_bot_relay.py:419-435`).
  Future<Map<String, dynamic>> roomApprove(
    String roomId, {
    required String memberId,
    required String taskId,
    required int executionGeneration,
    required String choice,
    required String requestId,
  }) async {
    if (roomId.isEmpty ||
        memberId.isEmpty ||
        taskId.isEmpty ||
        requestId.isEmpty ||
        executionGeneration < 1 ||
        (choice != 'once' && choice != 'deny')) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.approve', {
      'room_id': roomId,
      'member_id': memberId,
      'task_id': taskId,
      'execution_generation': executionGeneration,
      'choice': choice,
      'request_id': requestId,
    });
    if (raw['approved'] == false) _fail(WorkspaceFailure.unavailable);
    final result = raw['result'];
    return result is Map ? Map<String, dynamic>.from(result) : const {};
  }

  /// Grants one more discussion budget to a paused room discussion
  /// (`groups.continue`, `tui_gateway/contracts/groups_bot_relay.py:406-416`).
  Future<RoomLogEvent> roomContinue(
    String roomId, {
    required String discussionEventId,
  }) async {
    if (roomId.isEmpty || discussionEventId.isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.continue', {
      'room_id': roomId,
      'discussion_event_id': discussionEventId,
    });
    final event = raw['event'];
    if (raw['continued'] == false || event is! Map) {
      _fail(WorkspaceFailure.invalid);
    }
    return RoomLogEvent.fromJson(event);
  }

  /// Retries one indeterminate room task after explicit user confirmation
  /// (`groups.retry`, `tui_gateway/contracts/groups_bot_relay.py:438-461`).
  Future<RoomTaskReceipt> roomRetry(
    String roomId, {
    required String taskId,
    String? memberId,
    int? executionGeneration,
  }) async {
    if (roomId.isEmpty ||
        taskId.isEmpty ||
        (executionGeneration != null && executionGeneration < 1)) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.retry', {
      'room_id': roomId,
      'task_id': taskId,
      'member_id': ?memberId,
      'execution_generation': ?executionGeneration,
    });
    final task = raw['task'];
    if (raw['retried'] == false || task is! Map) {
      _fail(WorkspaceFailure.invalid);
    }
    return RoomTaskReceipt.fromJson(task);
  }

  /// Discards one indeterminate room task after explicit user confirmation
  /// (`groups.discard`, `tui_gateway/contracts/canonical.py:691-705`).
  Future<RoomTaskReceipt> roomDiscard(
    String roomId, {
    required String memberId,
    required String taskId,
    required int executionGeneration,
  }) async {
    if (roomId.isEmpty ||
        memberId.isEmpty ||
        taskId.isEmpty ||
        executionGeneration < 1) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.discard', {
      'room_id': roomId,
      'member_id': memberId,
      'task_id': taskId,
      'execution_generation': executionGeneration,
    });
    final task = raw['task'];
    if (raw['discarded'] == false || task is! Map) {
      _fail(WorkspaceFailure.invalid);
    }
    return RoomTaskReceipt.fromJson(task);
  }

  /// Uploads one attachment for a subsequent `groups.send` manifest
  /// (`groups.attachment.upload`, `tui_gateway/contracts/canonical.py:644-672`).
  Future<RoomAttachment> roomAttachmentUpload(
    String roomId, {
    required String uploadId,
    required String kind,
    required String name,
    required String mime,
    required Uint8List bytes,
  }) async {
    if (roomId.isEmpty ||
        uploadId.isEmpty ||
        name.trim().isEmpty ||
        mime.trim().isEmpty ||
        !const {'image', 'pdf', 'file'}.contains(kind) ||
        bytes.length > roomMaxAttachmentBytes) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.attachment.upload', {
      'room_id': roomId,
      'upload_id': uploadId,
      'kind': kind,
      'name': name.trim(),
      'mime': mime.trim(),
      'data_base64': base64Encode(bytes),
    });
    return RoomAttachment.fromJson(raw);
  }

  /// Downloads one committed attachment for a live room viewer
  /// (`groups.attachment.download`, `tui_gateway/contracts/canonical.py:675-688`).
  Future<RoomAttachmentBytes> roomAttachmentDownload(
    String roomId, {
    required String eventId,
    required String attachmentId,
  }) async {
    if (roomId.isEmpty || eventId.isEmpty || attachmentId.isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.attachment.download', {
      'room_id': roomId,
      'event_id': eventId,
      'attachment_id': attachmentId,
    });
    return RoomAttachmentBytes.fromJson(raw);
  }

  Future<RoomTombstone> roomDisband(String roomId, {String? cancelId}) async {
    final raw = await _rpcRoom('groups.disband', {
      'room_id': roomId,
      'cancel_id': ?cancelId,
    });
    final tombstone = raw['tombstone'];
    if (tombstone is! Map) _fail(WorkspaceFailure.invalid);
    return RoomTombstone.fromJson(tombstone);
  }

  // ── Cross-machine peer rooms (RoomLink) ─────────────────────────────────

  /// Mint one target-issued room/profile grant on the PEER gateway
  /// (`groups.peer.invite`, `tui_gateway/contracts/canonical.py:713-726`).
  Future<RoomPeerInvitation> roomPeerInvite({
    required String roomId,
    required String homeInstallId,
    required String authorityGatewayId,
    required int authorityEpoch,
    required String memberId,
    String? targetProfile,
    num ttlSeconds = 86400,
    num? statusTtlSeconds,
  }) async {
    if (roomId.isEmpty ||
        homeInstallId.isEmpty ||
        authorityGatewayId.isEmpty ||
        memberId.isEmpty ||
        authorityEpoch < 1 ||
        ttlSeconds < 60 ||
        ttlSeconds > 86400 ||
        (statusTtlSeconds != null &&
            (statusTtlSeconds < ttlSeconds || statusTtlSeconds > 30 * 86400))) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.peer.invite', {
      'room_id': roomId,
      'home_install_id': homeInstallId,
      'authority_gateway_id': authorityGatewayId,
      'authority_epoch': authorityEpoch,
      'member_id': memberId,
      'ttl_seconds': ttlSeconds,
      'status_ttl_seconds': ?statusTtlSeconds,
      if (targetProfile != null && targetProfile.isNotEmpty)
        'profile': targetProfile,
    });
    return RoomPeerInvitation.fromJson(raw);
  }

  /// Register and probe one scoped peer grant on the HOME gateway
  /// (`groups.peer.register`, `tui_gateway/contracts/canonical.py:737-747`).
  Future<RoomPeerRegistration> roomPeerRegister({
    required String roomId,
    required String memberId,
    required String targetUrl,
    required String targetProfile,
    required String grant,
    required Map<String, dynamic> catalog,
  }) async {
    if (roomId.isEmpty ||
        memberId.isEmpty ||
        targetUrl.isEmpty ||
        targetProfile.isEmpty ||
        grant.isEmpty ||
        catalog.isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRoom('groups.peer.register', {
      'room_id': roomId,
      'member_id': memberId,
      'target_url': targetUrl,
      'target_profile': targetProfile,
      'grant': grant,
      'catalog': catalog,
    });
    return RoomPeerRegistration.fromJson(raw);
  }

  /// Revoke one target-issued room grant on the PEER gateway using its exact
  /// profile scope (`groups.peer.revoke`,
  /// `tui_gateway/contracts/canonical.py:729-734`).
  Future<bool> roomPeerRevoke({
    required String grant,
    String? targetProfile,
  }) async {
    if (grant.isEmpty) _fail(WorkspaceFailure.invalid);
    final raw = await _rpcRoom('groups.peer.revoke', {
      'grant': grant,
      if (targetProfile != null && targetProfile.isNotEmpty)
        'profile': targetProfile,
    });
    return raw['revoked'] == true;
  }

  // ── Cross-gateway bot relay & teammate deliveries ───────────────────────

  static final _relayDeliveryIdPattern = RegExp(r'^[0-9a-f]{32,64}$');

  /// Read-only list of unsettled `message_agent` deliveries sent by [profile]
  /// (`bot_delivery.list`, `tui_gateway/contracts/groups_bot_relay.py:709-743`).
  Future<BotDeliveryListResult> botDeliveryList(String? profile) async {
    final raw = await _rpcRelay(profile, 'bot_delivery.list', const {});
    return BotDeliveryListResult.fromJson(raw);
  }

  /// Replace this gateway's view of agents on OTHER connections
  /// (`bot_relay.roster.sync`,
  /// `tui_gateway/contracts/groups_bot_relay.py:616-625`).
  Future<int> botRelayRosterSync(
    List<Map<String, dynamic>> agents, {
    String? profile,
  }) async {
    final raw = await _rpcRelay(profile, 'bot_relay.roster.sync', {
      'agents': agents,
    });
    return (raw['count'] as num?)?.toInt() ?? 0;
  }

  /// Atomically claim every pending cross-connection envelope queued on this
  /// gateway (`bot_relay.outbox.drain`,
  /// `tui_gateway/contracts/groups_bot_relay.py:628-650`).
  Future<List<BotRelayEnvelope>> botRelayOutboxDrain({String? profile}) async {
    final raw = await _rpcRelay(profile, 'bot_relay.outbox.drain', const {});
    final envelopes = raw['envelopes'];
    if (envelopes is! List) _fail(WorkspaceFailure.invalid);
    return List<BotRelayEnvelope>.unmodifiable([
      for (final item in envelopes)
        if (item is Map) BotRelayEnvelope.fromJson(item),
    ]);
  }

  /// Forward an identified DM to [targetProfile]'s authority on THIS gateway
  /// (`bot_relay.deliver`,
  /// `tui_gateway/contracts/groups_bot_relay.py:653-692`).
  ///
  /// On canonical sockets `CanonicalWire` translates `from_*` into the closed
  /// canonical `author` object and qualifies the sender stamp.
  Future<BotRelayDeliverReceipt> botRelayDeliver({
    required String deliveryId,
    required String targetProfile,
    required String message,
    String? fromProfile,
    String? fromHandle,
    String? fromConnection,
  }) async {
    if (!_relayDeliveryIdPattern.hasMatch(deliveryId) ||
        targetProfile.trim().isEmpty ||
        message.trim().isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    final raw = await _rpcRelay(targetProfile.trim(), 'bot_relay.deliver', {
      'id': deliveryId,
      'message': message,
      if (fromProfile != null && fromProfile.trim().isNotEmpty)
        'from_profile': fromProfile.trim(),
      if (fromHandle != null && fromHandle.trim().isNotEmpty)
        'from_handle': fromHandle.trim(),
      if (fromConnection != null && fromConnection.trim().isNotEmpty)
        'from_connection': fromConnection.trim(),
    });
    return BotRelayDeliverReceipt.fromJson(raw);
  }

  /// Write a relayed reply and/or typed error for envelope [deliveryId] on the
  /// SENDER gateway (`bot_relay.reply`,
  /// `tui_gateway/contracts/groups_bot_relay.py:695-703`).
  Future<bool> botRelayReply({
    required String deliveryId,
    String? reply,
    String? error,
    String? reason,
    String? profile,
  }) async {
    if (deliveryId.trim().isEmpty) _fail(WorkspaceFailure.invalid);
    final raw = await _rpcRelay(profile, 'bot_relay.reply', {
      'id': deliveryId.trim(),
      'reply': ?reply,
      'error': ?error,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return raw['ok'] == true;
  }

  // ── Bot Desktop ───────────────────────────────────────────────────────

  Future<DisplayStatus> displayStatus(String? profile) async {
    final raw = await _rpcBot(profile, 'display.status', {});
    return DisplayStatus.fromJson(raw);
  }

  Future<DisplayStatus> displayStart(String? profile) async {
    final raw = await _rpcBot(profile, 'display.start', {});
    return DisplayStatus.fromJson(raw);
  }

  Future<DisplayStatus> displayStop(
    String? profile, {
    bool force = false,
  }) async {
    final raw = await _rpcBot(profile, 'display.stop', {
      if (force) 'force': true,
    });
    return DisplayStatus.fromJson(raw);
  }

  Future<DisplayObserveResult> displayObserve(
    String? profile, {
    String? viewerId,
  }) async {
    final raw = await _rpcBot(profile, 'display.observe', {
      'viewer_id': ?viewerId,
    });
    return DisplayObserveResult.fromJson(raw);
  }

  /// The live screen for one `display.observe` ticket (single use, 30 s):
  /// raw RFB over `/api/display/ws`, same origin, no redirects.
  Future<BotDisplayChannel> openDisplayChannel(DisplayObserveResult observe) =>
      _guard(checkCurrent, () async {
        final socket = await _owner._dashboard.openBotDisplaySocket(
          displayTicket: observe.ticket,
          check: checkCurrent,
        );
        return WebSocketDisplayChannel(socket);
      });

  Future<DisplayThumbnail> displayThumbnail(String? profile) async {
    final raw = await _rpcBot(profile, 'display.thumbnail', {});
    return DisplayThumbnail.fromJson(raw);
  }

  /// Kick off the gateway's install flow and report the command it launched.
  Future<({bool started, String? command, String? profileKey})> displayInstall(
    String? profile,
  ) async {
    final raw = await _rpcBot(profile, 'display.install', {});
    return (
      started: raw['started'] == true,
      command: raw['command'] as String?,
      profileKey: raw['profile_key'] as String?,
    );
  }

  /// Follows the package install `display.install` starts for the profile
  /// whose key is [profileKey]: each `display.install.log` line, then
  /// `display.install.done` with the exit code (0 ok, -1 cancelled, -2 no
  /// sudo) and a fresh status. Returns the function that stops following.
  void Function() watchDisplayInstall({
    required String? profileKey,
    required void Function(String line) onLog,
    required void Function(int code, DisplayStatus? status) onDone,
  }) => _socket.watchEvents((event) {
    if (event.type != 'display.install.log' &&
        event.type != 'display.install.done') {
      return;
    }
    if (!isCurrent) return;
    final key = event.data['profile_key'];
    if (profileKey != null && key != profileKey) return;
    if (event.type == 'display.install.log') {
      final line = event.data['line'];
      if (line is String) onLog(line);
      return;
    }
    final code = event.data['code'];
    final status = event.data['status'];
    onDone(
      code is int ? code : 1,
      status is Map ? DisplayStatus.fromJson(status) : null,
    );
  });

  /// Takes the gateway's masked `display.install.sudo` prompt for
  /// [profileKey] (any profile when null). The password goes only into the
  /// response to that one request; it is never a param of any call.
  void Function() answerDisplayInstallSudo({
    required String? profileKey,
    required void Function(DisplayInstallSudoRequest request) onAsked,
  }) => _socket.handleServerRequests('display.install.sudo', (request) {
    final key = request.params['profile_key'];
    if (!isCurrent || (profileKey != null && key != profileKey)) return false;
    onAsked(DisplayInstallSudoRequest._(request));
    return true;
  });

  Future<DisplayLease> displayLeaseAcquire(
    String? profile,
    String viewerId, {
    String? reason,
  }) async {
    final raw = await _rpcBot(profile, 'display.lease.acquire', {
      'viewer_id': viewerId,
      'reason': ?reason,
    });
    final lease = raw['lease'];
    if (lease is! Map) _fail(WorkspaceFailure.invalid);
    return DisplayLease.fromJson(lease);
  }

  Future<DisplayLease> displayLeaseRelease(
    String? profile, {
    String? viewerId,
    bool force = false,
  }) async {
    final raw = await _rpcBot(profile, 'display.lease.release', {
      'viewer_id': ?viewerId,
      if (force) 'force': true,
    });
    final lease = raw['lease'];
    if (lease is! Map) _fail(WorkspaceFailure.invalid);
    return DisplayLease.fromJson(lease);
  }

  Future<DisplayStatus> displaySwitchSandboxImage(
    String? profile, {
    bool approve = true,
  }) async {
    final raw = await _rpcBot(profile, 'display.switchSandboxImage', {
      'approve': approve,
    });
    return DisplayStatus.fromJson(raw);
  }
}

const botCanonicalChatTitle = 'Bot Chat';
