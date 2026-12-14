part of 'remote_workspace.dart';

bool isProfileId(String value) =>
    value != 'current' && RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$').hasMatch(value);

class ProfileRoster {
  static final _choices = Expando<({String name, String install})>();

  /// A UI preference only. Always bind/verify a fresh scoped owner before
  /// using it. It is never shared with chat or another constructed gateway.
  String? get appliesTo {
    final choice = _choices[target.route.issuer];
    return choice != null &&
            choice.install == installId &&
            names.containsKey(choice.name)
        ? choice.name
        : null;
  }

  void rememberSettings(String name) {
    target.checkCurrent();
    if (installId != null && names.containsKey(name)) {
      _choices[target.route.issuer] = (name: name, install: installId!);
    }
  }

  void chooseAgain() => _choices[target.route.issuer] = null;
  const ProfileRoster._(this.target, this.installId, this.names, this._homes);
  final Map<String, String> _homes;
  final WorkspaceTarget target;
  final String? installId;
  final Map<String, String> names;
  static Future<ProfileRoster> read(WorkspaceTarget target) async {
    final result = await target.read(WorkspaceRead.profiles) as Map;
    final names = <String, String>{};
    final homes = <String, String>{};
    for (final row in result['profiles'] as List) {
      final name = row['name'] as String;
      if (!isProfileId(name) || names.containsKey(name)) {
        _fail(WorkspaceFailure.invalid);
      }
      names[name] = row['display_name'] as String? ?? '';
      final path = row['path'];
      if (path is String && _canonicalPath(path)) homes[name] = path;
    }
    return ProfileRoster._(
      target,
      result['install_id'] as String?,
      Map.unmodifiable(names),
      Map.unmodifiable(homes),
    );
  }

  Future<ProfileRoster> refresh() async {
    final result = await read(target);
    if (result.installId != installId) _fail(WorkspaceFailure.mismatch);
    return result;
  }

  Future<void> create(String name, {String? clone}) async {
    if (!isProfileId(name) || name == 'default') {
      _fail(WorkspaceFailure.invalid);
    }
    final before = await refresh();
    if (before.names.containsKey(name) ||
        clone != null && !before.names.containsKey(clone)) {
      _fail(WorkspaceFailure.mismatch);
    }
    final result = await target._withOwner(
      () => target._rpc('profiles.create', {
        'name': name,
        'clone_from': ?clone,
        'clone_all': false,
        'clone_channels': false,
        'no_alias': true,
        'mirror_credentials': false,
        'share_auth': false,
      }),
    );
    if (result['ok'] != true ||
        result['name'] != name ||
        !(await refresh()).names.containsKey(name)) {
      _fail(WorkspaceFailure.mismatch);
    }
  }

  Future<RemoteProfileAdmin> settings(
    WorkspaceTarget selected,
    String name,
  ) async {
    target.checkCurrent();
    selected.checkCurrent();
    if (target.route.storedSessionId != null ||
        selected.route.storedSessionId != null ||
        !names.containsKey(name) ||
        selected.effectiveProfile != name ||
        selected.route.connectionId != target.route.connectionId ||
        selected._owner.expectedBaseUrl != target._owner.expectedBaseUrl) {
      _fail(WorkspaceFailure.mismatch);
    }
    final other = await read(selected);
    target.checkCurrent();
    if (installId == null ||
        installId!.isEmpty ||
        other.installId != installId ||
        other._homes[name] != _homes[name] ||
        !other.names.containsKey(name)) {
      _fail(WorkspaceFailure.mismatch);
    }
    return RemoteProfileAdmin._(this, selected, name);
  }
}

typedef ProfileSoul = ({String content, bool exists});
typedef ProfileField = ({String key, bool isSet, String? listValue});

final Expando<bool> _channelDisabledByRelay = Expando(
  'ProfileChannel disabledByRelay',
);

/// Optional relay flag on [ProfileChannel] (`disabled_by_relay` in
/// `hermes_cli/web_routers/messaging.py`), stored outside the class so
/// stand-in test fakes do not throw [UnimplementedError].
extension ProfileChannelRelayInfo on ProfileChannel {
  bool get disabledByRelay => _channelDisabledByRelay[this] == true;
}

class ProfileChannel {
  ProfileChannel._(Map row)
    : id = row['id'] as String,
      name = row['name'] as String,
      enabled = row['enabled'] as bool,
      state = row['state'] as String? ?? 'unknown',
      fields = List.unmodifiable([
        for (final f in row['env_vars'] as List)
          (
            key: f['key'] as String,
            isSet: f['is_set'] as bool,
            listValue: f['is_list'] == true && f['is_password'] == false
                ? (f['value'] as String? ?? '')
                : null,
          ),
      ]) {
    if (row['disabled_by_relay'] == true) {
      _channelDisabledByRelay[this] = true;
    }
  }
  final String id, name, state;
  final bool enabled;
  final List<ProfileField> fields;
}

/// Validates a server-supplied external URL (`bot_url` or `portal_url`).
/// Only `https:` links with a non-empty host and no embedded credentials are
/// accepted.
Uri? parseSafeHttpsUri(Object? raw) {
  if (raw is! String) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > 2048) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

/// One installable catalog messaging platform returned in
/// `GET /api/messaging/platforms` (`available[]`,
/// `hermes_cli/catalog_platform_listing.py:36-50`).
final class MessagingCatalogPlatform {
  const MessagingCatalogPlatform({
    required this.name,
    required this.title,
    required this.badge,
    required this.summary,
    this.disclosure = '',
    this.blocked = '',
    this.blockedReason = '',
    this.installCommand = '',
  });

  final String name;
  final String title;
  final String badge;
  final String summary;
  final String disclosure;
  final String blocked;
  final String blockedReason;
  final String installCommand;

  bool get isBlocked => blocked.isNotEmpty;

  factory MessagingCatalogPlatform.fromJson(Map raw) {
    final name = raw['name'];
    if (name is! String || name.trim().isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    final title = raw['title'] is String && (raw['title'] as String).isNotEmpty
        ? (raw['title'] as String).trim()
        : name.trim();
    final badge = raw['badge'] is String ? (raw['badge'] as String).trim() : '';
    return MessagingCatalogPlatform(
      name: name.trim(),
      title: title,
      badge: badge == 'official' || badge == 'verified' ? badge : 'verified',
      summary: raw['summary'] is String
          ? (raw['summary'] as String).trim()
          : '',
      disclosure: raw['disclosure'] is String
          ? (raw['disclosure'] as String).trim()
          : '',
      blocked: raw['blocked'] is String
          ? (raw['blocked'] as String).trim()
          : '',
      blockedReason: raw['blocked_reason'] is String
          ? (raw['blocked_reason'] as String).trim()
          : '',
      installCommand: raw['install_command'] is String
          ? (raw['install_command'] as String).trim()
          : '',
    );
  }
}

/// Result of `POST /api/messaging/catalog/{name}/install`
/// (`hermes_cli/catalog_platform_listing.py:165-204`).
final class MessagingCatalogInstallResult {
  const MessagingCatalogInstallResult({
    required this.ok,
    this.pluginName = '',
    this.platforms = const [],
    this.warnings = const [],
    this.alreadyInstalled = false,
    this.error = '',
    this.installCommand = '',
  });

  final bool ok;
  final String pluginName;
  final List<String> platforms;
  final List<String> warnings;
  final bool alreadyInstalled;
  final String error;
  final String installCommand;

  factory MessagingCatalogInstallResult.fromJson(Map raw) {
    final ok = raw['ok'];
    if (ok is! bool) _fail(WorkspaceFailure.invalid);
    return MessagingCatalogInstallResult(
      ok: ok,
      pluginName: raw['plugin_name'] is String
          ? (raw['plugin_name'] as String).trim()
          : '',
      platforms: raw['platforms'] is List
          ? List<String>.unmodifiable(
              (raw['platforms'] as List).whereType<String>(),
            )
          : const [],
      warnings: raw['warnings'] is List
          ? List<String>.unmodifiable(
              (raw['warnings'] as List).whereType<String>(),
            )
          : const [],
      alreadyInstalled: raw['already_installed'] == true,
      error: raw['error'] is String ? (raw['error'] as String).trim() : '',
      installCommand: raw['install_command'] is String
          ? (raw['install_command'] as String).trim()
          : '',
    );
  }
}

/// Result of `POST /api/messaging/platforms/{platform_id}/test`
/// (`hermes_cli/web_routers/messaging.py:1348-1389`).
final class MessagingPlatformTestResult {
  const MessagingPlatformTestResult({
    required this.ok,
    required this.message,
    this.state,
    this.authPosture,
  });

  final bool ok;
  final String message;
  final String? state;
  final String? authPosture;

  factory MessagingPlatformTestResult.fromJson(Map raw) {
    final ok = raw['ok'];
    final message = raw['message'];
    if (ok is! bool || message is! String) _fail(WorkspaceFailure.invalid);
    return MessagingPlatformTestResult(
      ok: ok,
      message: message.trim(),
      state: raw['state'] is String ? (raw['state'] as String).trim() : null,
      authPosture: raw['auth_posture'] is String
          ? (raw['auth_posture'] as String).trim()
          : null,
    );
  }
}

/// Combined snapshot from `GET /api/messaging/platforms`
/// (`hermes_cli/web_routers/messaging.py:999-1020`).
final class ProfileChannelsSnapshot {
  const ProfileChannelsSnapshot({
    required this.platforms,
    this.available = const [],
    this.signature,
  });

  final List<ProfileChannel> platforms;
  final List<MessagingCatalogPlatform> available;
  final String? signature;
}

/// One linked user account returned by `GET /api/messaging/relay`
/// (`gateway/relay/link.py:207-218`, `apps/desktop/src/types/hermes.ts:421-425`).
final class RelayLinkedAccount {
  const RelayLinkedAccount({
    required this.platformUserId,
    this.displayName = '',
    this.handle = '',
  });

  final String platformUserId;
  final String displayName;
  final String handle;

  String get label {
    if (displayName.isNotEmpty) return displayName;
    if (handle.isNotEmpty) {
      return handle.startsWith('@') ? handle : '@$handle';
    }
    return platformUserId;
  }

  factory RelayLinkedAccount.fromJson(Map raw) {
    final id = raw['platformUserId'];
    if (id is! String || id.trim().isEmpty) _fail(WorkspaceFailure.invalid);
    return RelayLinkedAccount(
      platformUserId: id.trim(),
      displayName: raw['displayName'] is String
          ? (raw['displayName'] as String).trim()
          : '',
      handle: raw['handle'] is String ? (raw['handle'] as String).trim() : '',
    );
  }
}

/// Per-platform status from `GET /api/messaging/relay`.
final class RelayPlatformStatus {
  const RelayPlatformStatus({
    required this.platform,
    this.botUrl,
    this.accounts = const [],
  });

  final String platform;
  final Uri? botUrl;
  final List<RelayLinkedAccount> accounts;

  factory RelayPlatformStatus.fromJson(Map raw) {
    final platform = raw['platform'];
    if (platform is! String || platform.trim().isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    return RelayPlatformStatus(
      platform: platform.trim(),
      botUrl: parseSafeHttpsUri(raw['bot_url']),
      accounts: raw['accounts'] is List
          ? List<RelayLinkedAccount>.unmodifiable([
              for (final row in raw['accounts'] as List)
                if (row is Map) RelayLinkedAccount.fromJson(row),
            ])
          : const [],
    );
  }
}

/// Top-level response of `GET /api/messaging/relay`
/// (`hermes_cli/web_routers/messaging_relay.py:44-47`).
final class RelayLinksStatus {
  const RelayLinksStatus({
    required this.managedBy,
    this.portalUrl,
    this.platforms = const [],
  });

  final String managedBy;
  final Uri? portalUrl;
  final List<RelayPlatformStatus> platforms;

  bool get isPortalManaged => managedBy == 'portal';

  factory RelayLinksStatus.fromJson(Map raw) {
    final platformsRaw = raw['platforms'];
    if (platformsRaw is! List) _fail(WorkspaceFailure.invalid);
    return RelayLinksStatus(
      managedBy: raw['managed_by'] is String
          ? (raw['managed_by'] as String).trim()
          : 'connector',
      portalUrl: parseSafeHttpsUri(raw['portal_url']),
      platforms: List<RelayPlatformStatus>.unmodifiable([
        for (final row in platformsRaw)
          if (row is Map) RelayPlatformStatus.fromJson(row),
      ]),
    );
  }
}

/// One-time `/link <code>` grant returned by
/// `POST /api/messaging/relay/{platform}/link` (`gateway/relay/link.py:182-199`).
/// [code] and [command] are sensitive credentials and are omitted from
/// [toString] so they never leak into logs or error reports.
final class RelayLinkCode {
  RelayLinkCode._(
    this._owner, {
    required this.platform,
    required this.code,
    required this.command,
    this.expiresAt,
    this.botUrl,
  });

  final RemoteProfileAdmin _owner;
  final String platform;
  final String code;
  final String command;
  final DateTime? expiresAt;
  final Uri? botUrl;

  bool get isExpired =>
      expiresAt != null && !DateTime.now().isBefore(expiresAt!);

  @override
  String toString() => 'RelayLinkCode(platform: $platform)';
}

/// Poll state returned by `GET /api/messaging/relay/link/{code}`
/// (`gateway/relay/link.py:201-204`).
final class RelayLinkCodeState {
  const RelayLinkCodeState({required this.state, this.reason});

  final String state;
  final String? reason;

  bool get isPending => state == 'pending';
  bool get isInactive => state == 'inactive';
  bool get isRefused => state == 'refused';

  factory RelayLinkCodeState.fromJson(Map raw) {
    final state = raw['state'];
    if (state is! String ||
        !const {'pending', 'inactive', 'refused'}.contains(state)) {
      _fail(WorkspaceFailure.invalid);
    }
    return RelayLinkCodeState(
      state: state,
      reason:
          raw['reason'] is String && (raw['reason'] as String).trim().isNotEmpty
          ? (raw['reason'] as String).trim()
          : null,
    );
  }
}

enum MessagingRelayFailure { notReady, refused }

final class MessagingRelayException extends WorkspaceException {
  const MessagingRelayException(this.detail)
    : super(WorkspaceFailure.unavailable);

  final MessagingRelayFailure detail;
}

typedef ProfilePair = ({
  String platform,
  String user,
  String? request,
  bool pending,
});
typedef ProfileHook = ({
  String name,
  String signature,
  String url,
  bool enabled,
});

final class TelegramSetup {
  TelegramSetup._(this._owner, this.id, this.payload, this.expires);
  final RemoteProfileAdmin _owner;
  final String id, payload;
  final DateTime expires;
}

/// Lifecycle states returned by `hermes_cli/web_routers/messaging.py` for
/// WhatsApp QR onboarding (`/api/messaging/whatsapp/onboarding/*`).
enum WhatsAppOnboardingState {
  starting,
  installing,
  waiting,
  connected,
  expired,
  error,
  cancelled,
}

enum WhatsAppOnboardingFailure { busy, notReady }

final class WhatsAppOnboardingException extends WorkspaceException {
  const WhatsAppOnboardingException(this.detail)
    : super(WorkspaceFailure.unavailable);

  final WhatsAppOnboardingFailure detail;
}

/// One WhatsApp QR pairing snapshot bound to the [RemoteProfileAdmin] that
/// started it. [qrPayload] is a sensitive Baileys pairing credential and is
/// omitted from [toString] so it cannot leak into logs or error reports.
final class WhatsAppSetup {
  WhatsAppSetup._(
    this._owner, {
    required this.id,
    required this.status,
    required this.mode,
    required this.allowedUsers,
    required this.expires,
    this.qrPayload,
    this.accountId,
    this.accountName,
    this.accountPhone,
    this.error,
  });

  final RemoteProfileAdmin _owner;
  final String id;
  final WhatsAppOnboardingState status;
  final String mode;
  final String allowedUsers;
  final DateTime expires;
  final String? qrPayload;
  final String? accountId;
  final String? accountName;
  final String? accountPhone;
  final String? error;

  bool get isTerminal =>
      status == WhatsAppOnboardingState.connected ||
      status == WhatsAppOnboardingState.expired ||
      status == WhatsAppOnboardingState.error ||
      status == WhatsAppOnboardingState.cancelled;

  @override
  String toString() => 'WhatsAppSetup(id: $id, status: ${status.name})';
}

final class ProfileBackup {
  ProfileBackup._(this._owner, this.pid, this.archive);
  final RemoteProfileAdmin _owner;
  final int pid;
  final String archive;
}

/// Profile admin handles constructed by this library that may offer live push
/// events via their bound [WorkspaceTarget]. Kept outside the class (like
/// [DesktopGatewayVoice]) so a stand-in fake implementing [RemoteProfileAdmin]
/// reports live events as absent (`null`) without throwing.
final Expando<bool> _servesAdminEvents = Expando('RemoteProfileAdmin events');

/// Optional live gateway-event seam on [RemoteProfileAdmin].
extension RemoteProfileAdminLiveEvents on RemoteProfileAdmin {
  /// Observes gateway-pushed change events (such as `platforms.changed` and
  /// `pairing.changed`) on the already-connected profile socket while this
  /// admin handle remains current, or `null` when this handle does not offer
  /// live events (a stand-in fake or a closed transport). Never dials a new
  /// socket.
  GatewayFilteredEventWatch? get liveEventWatcher {
    if (_servesAdminEvents[this] != true) return null;
    final targetWatch = _target.liveEventWatcher;
    if (targetWatch == null) return null;
    return (types, onEvent) => targetWatch(types, (event) {
      if (!roster.target.isCurrent || !_target.isCurrent) return;
      onEvent(event);
    });
  }
}

class RemoteProfileAdmin {
  RemoteProfileAdmin._(this.roster, this._target, this.name) {
    _servesAdminEvents[this] = true;
  }
  final ProfileRoster roster;
  final WorkspaceTarget _target;
  final String name;
  void check() {
    roster.target.checkCurrent();
    _target.checkCurrent();
  }

  Future<Map> _request(
    ProfileDashboardOp op, {
    String? key,
    String? subkey,
    Map<String, Object?>? fields,
    Map<String, String> query = const {},
    void Function()? peerCheck,
  }) {
    void fence() {
      check();
      peerCheck?.call();
    }

    return _guard(fence, () async {
      final response = await _target._owner._dashboard.profileOperation(
        op,
        check: fence,
        key: key,
        subkey: subkey,
        fields: fields,
        query: query,
      );
      if (response is! Map) _fail(WorkspaceFailure.invalid);
      return response;
    });
  }

  Future<void> _ok(
    ProfileDashboardOp op, {
    String? key,
    Map<String, Object?>? fields,
  }) async {
    if ((await _request(op, key: key, fields: fields))['ok'] != true) {
      _fail(WorkspaceFailure.unavailable);
    }
  }

  Future<ProfileSoul> soul() async {
    final r = await _request(ProfileDashboardOp.soul);
    return (content: r['content'] as String, exists: r['exists'] as bool);
  }

  Future<void> saveSoul(ProfileSoul before, String value) async {
    if (await soul() != before) _fail(WorkspaceFailure.mismatch);
    await _ok(ProfileDashboardOp.saveSoul, fields: {'content': value});
    if ((await soul()).content != value) _fail(WorkspaceFailure.mismatch);
  }

  Future<void> rename(String value) async {
    if (value.isEmpty ||
        value.trim() != value ||
        value.length > 64 ||
        (name != 'default' && (!isProfileId(value) || value == 'default'))) {
      _fail(WorkspaceFailure.invalid);
    }
    final before = await roster.refresh();
    if (!before.names.containsKey(name) ||
        name != 'default' && before.names.containsKey(value)) {
      _fail(WorkspaceFailure.mismatch);
    }
    final r = await _request(
      ProfileDashboardOp.rename,
      fields: {'new_name': value},
    );
    final after = await roster.refresh();
    if (r['ok'] != true ||
        (name == 'default'
            ? r['name'] != 'default' || after.names[name] != value
            : r['name'] != value ||
                  !after.names.containsKey(value) ||
                  after.names.containsKey(name))) {
      _fail(WorkspaceFailure.mismatch);
    }
  }

  Future<bool> remove() async {
    if (name == 'default' ||
        !(await roster.refresh()).names.containsKey(name)) {
      _fail(WorkspaceFailure.mismatch);
    }
    final r = await _request(ProfileDashboardOp.remove);
    if (r['ok'] != true || (await roster.refresh()).names.containsKey(name)) {
      _fail(WorkspaceFailure.mismatch);
    }
    return r['settlement_pending'] != true;
  }

  Future<String> exportProfile() async {
    final r = await _request(ProfileDashboardOp.export, fields: {});
    final path = r['archive'];
    if (r['ok'] != true ||
        path is! String ||
        !_canonicalPath(path) ||
        !path.endsWith('.tar.gz')) {
      _fail(WorkspaceFailure.invalid);
    }
    return path;
  }

  Future<PortableProfileBundle> portableExport(void Function() view) async {
    void fence() {
      view();
      check();
    }

    final r = await _request(
      ProfileDashboardOp.export,
      fields: {},
      peerCheck: view,
    );
    final path = r['archive'];
    if (r['ok'] != true ||
        path is! String ||
        !_canonicalPath(path) ||
        !RegExp(
          '^$name-[0-9]{8}-[0-9]{6}\\.tar\\.gz\u0024',
        ).hasMatch(path.split(RegExp(r'[/\\]')).last)) {
      _fail(WorkspaceFailure.invalid);
    }
    return _guard(fence, () async {
      final bytes = await _target._owner._dashboard.downloadProfileExport(
        path,
        fence,
      );
      final bundle = await PortableProfileBundle.inspect(bytes);
      if (bundle.profile != name) _fail(WorkspaceFailure.mismatch);
      return bundle;
    });
  }

  Future<Object?> bundledPresentation() async {
    final r = await _request(ProfileDashboardOp.desktopOverlay);
    if (r['exists'] is! bool) _fail(WorkspaceFailure.invalid);
    return r['exists'] == true ? r['desktop'] : null;
  }

  Future<Object?> importPortable(
    PortableProfileBundle bundle,
    Set<String> reviewed,
    String dest,
    void Function() view,
  ) async {
    void fence() {
      view();
      check();
    }

    if (!isProfileId(dest) ||
        dest == 'default' ||
        (await roster.refresh()).names.containsKey(dest)) {
      _fail(WorkspaceFailure.invalid);
    }
    final expectedHome = roster._homes[name];
    if (expectedHome == null ||
        (await roster.refresh())._homes[name] != expectedHome) {
      _fail(WorkspaceFailure.mismatch);
    }
    final bytes = bundle.encode(reviewed);
    final r = await _guard(
      fence,
      () => _target._owner._dashboard.stageProfileBundle(bytes, fence),
    );
    final desc = r['staged_upload'], path = r['path'];
    if (r['ok'] != true ||
        r['size'] != bytes.length ||
        path is! String ||
        !_canonicalPath(path) ||
        desc is! Map ||
        desc['install_id'] != roster.installId ||
        desc['path'] != path ||
        desc['profile_home'] != expectedHome) {
      _fail(WorkspaceFailure.mismatch);
    }
    final home = (desc['profile_home'] as String).replaceAll('\\', '/');
    final canonical = path.replaceAll('\\', '/');
    if (!canonical.startsWith('$home/uploads/') ||
        !RegExp(
          r'^web-[0-9a-f]{16}-profile\.tar\.gz$',
        ).hasMatch(canonical.substring('$home/uploads/'.length))) {
      _fail(WorkspaceFailure.mismatch);
    }
    return importProfile(path, dest, view: view);
  }

  Future<Object?> importProfile(
    String archive,
    String dest, {
    void Function()? view,
  }) async {
    if (!isProfileId(dest) ||
        dest == 'default' ||
        !_canonicalPath(archive) ||
        !archive.endsWith('.tar.gz')) {
      _fail(WorkspaceFailure.invalid);
    }
    if ((await roster.refresh()).names.containsKey(dest)) {
      _fail(WorkspaceFailure.mismatch);
    }
    final r = await _request(
      ProfileDashboardOp.importArchive,
      fields: {'archive': archive, 'name': dest},
      peerCheck: view,
    );
    if (r['ok'] != true ||
        r['name'] != dest ||
        !(await roster.refresh()).names.containsKey(dest)) {
      _fail(WorkspaceFailure.mismatch);
    }
    return r['desktop'];
  }

  Future<List<ProfileChannel>> channels() async => [
    for (final row
        in (await _request(ProfileDashboardOp.channels))['platforms'] as List)
      ProfileChannel._(row as Map),
  ];
  Future<bool> updateChannel(
    ProfileChannel channel,
    bool enabled,
    Map<String, String> env,
    List<String> clear,
  ) async {
    final keys = channel.fields.map((f) => f.key).toSet();
    if (!keys.containsAll({...env.keys, ...clear}) ||
        clear.any(env.containsKey)) {
      _fail(WorkspaceFailure.invalid);
    }
    final r = await _request(
      ProfileDashboardOp.channel,
      key: channel.id,
      fields: {'enabled': enabled, 'env': env, 'clear_env': clear},
    );
    final saved = (await channels()).where((c) => c.id == channel.id).single;
    if (r['ok'] != true ||
        r['platform'] != channel.id ||
        saved.enabled != enabled ||
        env.entries.any(
          (e) => !saved.fields.any(
            (f) =>
                f.key == e.key &&
                f.isSet &&
                (f.listValue == null || f.listValue == e.value),
          ),
        ) ||
        clear.any((k) => !saved.fields.any((f) => f.key == k && !f.isSet))) {
      _fail(WorkspaceFailure.mismatch);
    }
    return r['hot_served'] == true;
  }

  Future<List<ProfilePair>> pairs() async {
    final r = await _request(ProfileDashboardOp.pairs);
    return [
      for (final group in ['pending', 'approved'])
        for (final row in r[group] as List)
          (
            platform: row['platform'] as String,
            user: row['user_id'] as String,
            request: row['request_id'] as String?,
            pending: group == 'pending',
          ),
    ];
  }

  Future<void> changePair(ProfilePair pair) async {
    if (!(await pairs()).contains(pair)) _fail(WorkspaceFailure.mismatch);
    final id = pair.request;
    if (pair.pending && !RegExp(r'^[a-f0-9]{16}$').hasMatch(id ?? '')) {
      _fail(WorkspaceFailure.unsupported);
    }
    final r = await _request(
      pair.pending ? ProfileDashboardOp.approve : ProfileDashboardOp.revoke,
      fields: {
        'platform': pair.platform,
        if (!pair.pending) 'user_id': pair.user else 'request_id': id,
      },
    );
    if (r['ok'] != true ||
        pair.pending && r['user']?['user_id'] != pair.user ||
        (await pairs()).any(
              (p) =>
                  p.platform == pair.platform &&
                  p.user == pair.user &&
                  !p.pending,
            ) !=
            pair.pending) {
      _fail(WorkspaceFailure.mismatch);
    }
  }

  Future<({bool enabled, List<ProfileHook> entries})> hooks() async {
    final r = await _request(ProfileDashboardOp.hooks);
    return (
      enabled: r['enabled'] as bool,
      entries: [
        for (final h in r['subscriptions'] as List)
          (
            name: h['name'] as String,
            signature: h['signature'] as String? ?? 'unpinned',
            url: h['url'] as String,
            enabled: h['enabled'] as bool,
          ),
      ],
    );
  }

  Future<bool> enableHooks() async {
    final r = await _request(ProfileDashboardOp.enableHooks, fields: {});
    if (r['ok'] != true || !(await hooks()).enabled) {
      _fail(WorkspaceFailure.mismatch);
    }
    return r['needs_restart'] == true;
  }

  Future<({String url, String secret})> createHook({
    required String route,
    required String signature,
    required List<String> events,
    required String delivery,
    required String prompt,
    required List<String> skills,
    bool direct = false,
    String chatId = '',
  }) async {
    if (!isProfileId(route) ||
        !{'generic', 'github', 'gitlab', 'linear'}.contains(signature) ||
        delivery.isEmpty ||
        direct && delivery == 'log') {
      _fail(WorkspaceFailure.invalid);
    }
    final before = await hooks();
    if (!before.enabled || before.entries.any((e) => e.name == route)) {
      _fail(WorkspaceFailure.mismatch);
    }
    final r = await _request(
      ProfileDashboardOp.createHook,
      fields: {
        'name': route,
        'signature': signature,
        'events': events,
        'deliver': delivery,
        'deliver_only': direct,
        if (chatId.isNotEmpty) 'deliver_chat_id': chatId,
        'prompt': prompt,
        'skills': skills,
      },
    );
    if (r['name'] != route ||
        r['secret'] is! String ||
        (r['secret'] as String).isEmpty ||
        !(await hooks()).entries.any(
          (h) =>
              h.name == route && h.signature == signature && h.url == r['url'],
        )) {
      _fail(WorkspaceFailure.mismatch);
    }
    return (url: r['url'] as String, secret: r['secret'] as String);
  }

  Future<void> changeHook(ProfileHook hook, {required bool delete}) async {
    if (!(await hooks()).entries.contains(hook)) {
      _fail(WorkspaceFailure.mismatch);
    }
    await _ok(
      delete ? ProfileDashboardOp.deleteHook : ProfileDashboardOp.toggleHook,
      key: hook.name,
      fields: delete ? null : {'enabled': !hook.enabled},
    );
    final after = (await hooks()).entries.where((h) => h.name == hook.name);
    if (delete
        ? after.isNotEmpty
        : after.length != 1 || after.single.enabled == hook.enabled) {
      _fail(WorkspaceFailure.mismatch);
    }
  }

  Future<TelegramSetup> startTelegram(String bot) async {
    final r = await _request(
      ProfileDashboardOp.telegramStart,
      fields: {'bot_name': bot},
    );
    final payload = r['qr_payload'] as String;
    final uri = Uri.tryParse(payload);
    if (payload.length > 800 ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host != 't.me' ||
        !uri.path.startsWith('/newbot/') ||
        r['deep_link'] != payload ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort) {
      _fail(WorkspaceFailure.invalid);
    }
    return TelegramSetup._(
      this,
      r['pairing_id'] as String,
      payload,
      DateTime.parse(r['expires_at'] as String),
    );
  }

  Future<({bool ready, String user, String bot})> telegramStatus(
    TelegramSetup setup,
  ) async {
    if (setup._owner != this || !setup.expires.isAfter(DateTime.now())) {
      _fail(WorkspaceFailure.unavailable);
    }
    final r = await _request(ProfileDashboardOp.telegramStatus, key: setup.id);
    if (!{'waiting', 'ready'}.contains(r['status'])) {
      _fail(WorkspaceFailure.invalid);
    }
    return (
      ready: r['status'] == 'ready',
      user: r['owner_user_id'] as String? ?? '',
      bot: r['bot_username'] as String? ?? '',
    );
  }

  Future<bool> applyTelegram(TelegramSetup setup, List<String> users) async {
    if (users.isEmpty ||
        users.any((u) => !RegExp(r'^[0-9]+$').hasMatch(u)) ||
        !(await telegramStatus(setup)).ready) {
      _fail(WorkspaceFailure.invalid);
    }
    final r = await _request(
      ProfileDashboardOp.telegramApply,
      key: setup.id,
      fields: {'allowed_user_ids': users},
    );
    if (r['ok'] != true ||
        r['platform'] != 'telegram' ||
        !(await channels()).any(
          (c) =>
              c.id == 'telegram' &&
              c.enabled &&
              c.fields.any(
                (f) =>
                    f.key == 'TELEGRAM_ALLOWED_USERS' &&
                    f.listValue == users.join(','),
              ),
        )) {
      _fail(WorkspaceFailure.mismatch);
    }
    return r['needs_restart'] == true;
  }

  Future<void> cancelTelegram(TelegramSetup setup) {
    if (setup._owner != this) _fail(WorkspaceFailure.mismatch);
    return _ok(ProfileDashboardOp.telegramCancel, key: setup.id);
  }

  static WhatsAppOnboardingState _parseWhatsAppState(Object? raw) =>
      switch (raw) {
        'starting' => WhatsAppOnboardingState.starting,
        'installing' => WhatsAppOnboardingState.installing,
        'waiting' => WhatsAppOnboardingState.waiting,
        'connected' => WhatsAppOnboardingState.connected,
        'expired' => WhatsAppOnboardingState.expired,
        'error' => WhatsAppOnboardingState.error,
        'cancelled' => WhatsAppOnboardingState.cancelled,
        _ => _fail(WorkspaceFailure.invalid),
      };

  static String _normalizeWhatsAppMode(String mode) {
    final normalized = mode.trim().toLowerCase();
    if (normalized != 'bot' && normalized != 'self-chat') {
      _fail(WorkspaceFailure.invalid);
    }
    return normalized;
  }

  static String _normalizeWhatsAppAllowedUsers(String raw) => raw
      .split(',')
      .map((part) => part.replaceAll(' ', '').trim())
      .where((part) => part.isNotEmpty)
      .join(',');

  WhatsAppSetup _parseWhatsAppSetup(Map r) {
    final pairingId = r['pairing_id'];
    final expiresRaw = r['expires_at'];
    final modeRaw = r['mode'];
    if (pairingId is! String ||
        pairingId.isEmpty ||
        expiresRaw is! String ||
        modeRaw is! String) {
      _fail(WorkspaceFailure.invalid);
    }
    final expires = DateTime.tryParse(expiresRaw);
    if (expires == null) _fail(WorkspaceFailure.invalid);
    final mode = _normalizeWhatsAppMode(modeRaw);
    final status = _parseWhatsAppState(r['status']);
    final qrRaw = r['qr_payload'];
    String? qrPayload;
    if (qrRaw != null) {
      if (qrRaw is! String || qrRaw.length > 2048) {
        _fail(WorkspaceFailure.invalid);
      }
      final trimmed = qrRaw.trim();
      if (trimmed.isNotEmpty) qrPayload = trimmed;
    }
    String? optStr(String key) {
      final v = r[key];
      if (v == null) return null;
      if (v is! String) _fail(WorkspaceFailure.invalid);
      final trimmed = v.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    return WhatsAppSetup._(
      this,
      id: pairingId,
      status: status,
      mode: mode,
      allowedUsers: r['allowed_users'] is String
          ? (r['allowed_users'] as String).trim()
          : '',
      expires: expires,
      qrPayload: qrPayload,
      accountId: optStr('account_id'),
      accountName: optStr('account_name'),
      accountPhone: optStr('account_phone'),
      error: optStr('error'),
    );
  }

  /// Starts WhatsApp QR onboarding on the target profile
  /// (`POST /api/messaging/whatsapp/onboarding/start`).
  ///
  /// Throws [WorkspaceException] with [WorkspaceFailure.unsupported] when an
  /// older gateway lacks the route (HTTP 404), or
  /// [WhatsAppOnboardingException] when another setup holds the session lock
  /// (HTTP 409).
  Future<WhatsAppSetup> startWhatsApp({
    String mode = 'bot',
    String allowedUsers = '',
    bool resetSession = false,
  }) async {
    final validMode = _normalizeWhatsAppMode(mode);
    final normalizedAllowed = _normalizeWhatsAppAllowedUsers(allowedUsers);
    return _guard(check, () async {
      try {
        final response = await _target._owner._dashboard.profileOperation(
          ProfileDashboardOp.whatsappStart,
          check: check,
          fields: {
            'mode': validMode,
            'allowed_users': normalizedAllowed,
            'reset_session': resetSession,
          },
        );
        if (response is! Map) _fail(WorkspaceFailure.invalid);
        return _parseWhatsAppSetup(response);
      } on DashboardHttpException catch (e) {
        if (e.statusCode == 409) {
          throw const WhatsAppOnboardingException(
            WhatsAppOnboardingFailure.busy,
          );
        }
        rethrow;
      }
    });
  }

  /// Polls WhatsApp QR onboarding status
  /// (`GET /api/messaging/whatsapp/onboarding/{pairing_id}`).
  ///
  /// HTTP 410 (or 404 after a session was already started) is returned as a
  /// terminal [WhatsAppOnboardingState.expired] snapshot so callers stop
  /// polling cleanly.
  Future<WhatsAppSetup> whatsappStatus(WhatsAppSetup setup) async {
    if (setup._owner != this) _fail(WorkspaceFailure.mismatch);
    return _guard(check, () async {
      try {
        final response = await _target._owner._dashboard.profileOperation(
          ProfileDashboardOp.whatsappStatus,
          check: check,
          key: setup.id,
        );
        if (response is! Map) _fail(WorkspaceFailure.invalid);
        return _parseWhatsAppSetup(response);
      } on DashboardHttpException catch (e) {
        if (e.statusCode == 410 || e.statusCode == 404) {
          return WhatsAppSetup._(
            this,
            id: setup.id,
            status: WhatsAppOnboardingState.expired,
            mode: setup.mode,
            allowedUsers: setup.allowedUsers,
            expires: setup.expires,
          );
        }
        rethrow;
      }
    });
  }

  /// Persists a connected WhatsApp pairing
  /// (`POST /api/messaging/whatsapp/onboarding/{pairing_id}/apply`) and reads
  /// back the profile's messaging channels to verify WhatsApp is enabled.
  Future<({bool needsRestart, List<ProfileChannel> channels})> applyWhatsApp(
    WhatsAppSetup setup, {
    String? mode,
    String? allowedUsers,
  }) async {
    if (setup._owner != this ||
        setup.status != WhatsAppOnboardingState.connected) {
      _fail(WorkspaceFailure.invalid);
    }
    final validMode = mode == null ? null : _normalizeWhatsAppMode(mode);
    final normalizedAllowed = allowedUsers == null
        ? null
        : _normalizeWhatsAppAllowedUsers(allowedUsers);
    final r = await _guard(check, () async {
      try {
        final response = await _target._owner._dashboard.profileOperation(
          ProfileDashboardOp.whatsappApply,
          check: check,
          key: setup.id,
          fields: {'mode': ?validMode, 'allowed_users': ?normalizedAllowed},
        );
        if (response is! Map) _fail(WorkspaceFailure.invalid);
        return response;
      } on DashboardHttpException catch (e) {
        if (e.statusCode == 409) {
          throw const WhatsAppOnboardingException(
            WhatsAppOnboardingFailure.notReady,
          );
        }
        rethrow;
      }
    });
    final updatedChannels = await channels();
    if (r['ok'] != true ||
        r['platform'] != 'whatsapp' ||
        !updatedChannels.any((c) => c.id == 'whatsapp' && c.enabled)) {
      _fail(WorkspaceFailure.mismatch);
    }
    return (
      needsRestart: r['needs_restart'] == true,
      channels: updatedChannels,
    );
  }

  /// Cancels an active WhatsApp QR pairing session
  /// (`DELETE /api/messaging/whatsapp/onboarding/{pairing_id}`).
  Future<void> cancelWhatsApp(WhatsAppSetup setup) {
    if (setup._owner != this) _fail(WorkspaceFailure.mismatch);
    return _ok(ProfileDashboardOp.whatsappCancel, key: setup.id);
  }

  Future<Uint8List> backupBytes(ProfileBackup receipt) async {
    if (!await backupDone(receipt)) _fail(WorkspaceFailure.unavailable);
    return _guard(
      check,
      () =>
          _target._owner._dashboard.downloadAgentBackup(receipt.archive, check),
    );
  }

  Future<ProfileBackup> startBackup({void Function()? peerCheck}) async {
    final r = await _request(
      ProfileDashboardOp.backup,
      fields: {},
      peerCheck: peerCheck,
    );
    final path = r['archive'];
    if (r['ok'] != true ||
        r['pid'] is! int ||
        (r['pid'] as int) <= 0 ||
        r['name'] != 'backup' ||
        path is! String ||
        !_canonicalPath(path) ||
        !path.endsWith('.zip')) {
      _fail(WorkspaceFailure.invalid);
    }
    return ProfileBackup._(this, r['pid'] as int, path);
  }

  Future<bool> backupDone(ProfileBackup backup) async {
    if (backup._owner != this) _fail(WorkspaceFailure.mismatch);
    final r = await _request(ProfileDashboardOp.backupStatus);
    if (r['pid'] != backup.pid || r['name'] != 'backup') {
      _fail(WorkspaceFailure.mismatch);
    }
    if (r['running'] == true) return false;
    if (r['running'] != false || r['exit_code'] != 0) {
      _fail(WorkspaceFailure.unavailable);
    }
    return true;
  }
}

/// Messaging setup parity operations on [RemoteProfileAdmin]:
/// - Platform test (`POST /api/messaging/platforms/{id}/test`)
/// - Catalog platform listing & install (`GET /api/messaging/platforms`,
///   `POST /api/messaging/catalog/{name}/install`)
/// - Team Gateway shared-bot Messaging Relay (`GET/POST/DELETE /api/messaging/relay/*`)
///
/// Implemented as an extension guarded by [_servesAdminEvents] so stand-in test
/// fakes implementing [RemoteProfileAdmin] stay compatible without throwing
/// [UnimplementedError].
extension RemoteProfileAdminMessagingSetup on RemoteProfileAdmin {
  bool get _isRealAdmin => _servesAdminEvents[this] == true;

  /// Reads installed messaging platforms together with any installable
  /// catalog platforms (`available`) from `GET /api/messaging/platforms`.
  Future<ProfileChannelsSnapshot> channelsSnapshot() async {
    if (!_isRealAdmin) {
      return ProfileChannelsSnapshot(platforms: await channels());
    }
    final r = await _request(ProfileDashboardOp.channels);
    final rawPlatforms = r['platforms'];
    if (rawPlatforms is! List) _fail(WorkspaceFailure.invalid);
    final rawAvailable = r['available'];
    return ProfileChannelsSnapshot(
      platforms: List<ProfileChannel>.unmodifiable([
        for (final row in rawPlatforms) ProfileChannel._(row as Map),
      ]),
      available: rawAvailable is List
          ? List<MessagingCatalogPlatform>.unmodifiable([
              for (final row in rawAvailable)
                if (row is Map) MessagingCatalogPlatform.fromJson(row),
            ])
          : const [],
      signature: r['signature'] is String ? r['signature'] as String : null,
    );
  }

  /// Runs a non-destructive platform configuration/connectivity check
  /// (`POST /api/messaging/platforms/{platform_id}/test`).
  Future<MessagingPlatformTestResult> testChannel(String platformId) async {
    if (!_isRealAdmin) _fail(WorkspaceFailure.unsupported);
    final id = platformId.trim();
    if (id.isEmpty) _fail(WorkspaceFailure.invalid);
    final r = await _request(ProfileDashboardOp.channelTest, key: id);
    return MessagingPlatformTestResult.fromJson(r);
  }

  /// Installs and enables one catalog messaging platform into this profile
  /// (`POST /api/messaging/catalog/{name}/install`).
  Future<MessagingCatalogInstallResult> installCatalogPlatform(
    String name,
  ) async {
    if (!_isRealAdmin) _fail(WorkspaceFailure.unsupported);
    final trimmed = name.trim();
    if (trimmed.isEmpty) _fail(WorkspaceFailure.invalid);
    final r = await _request(
      ProfileDashboardOp.catalogInstall,
      key: trimmed,
      fields: const {},
    );
    return MessagingCatalogInstallResult.fromJson(r);
  }

  Future<Map> _relayRequest(
    ProfileDashboardOp op, {
    String? key,
    String? subkey,
  }) {
    if (!_isRealAdmin) _fail(WorkspaceFailure.unsupported);
    return _guard(check, () async {
      try {
        final response = await _target._owner._dashboard.profileOperation(
          op,
          check: check,
          key: key,
          subkey: subkey,
        );
        if (response is! Map) _fail(WorkspaceFailure.invalid);
        return response;
      } on DashboardHttpException catch (e) {
        if (e.statusCode == 503) {
          throw const MessagingRelayException(MessagingRelayFailure.notReady);
        }
        if (e.statusCode == 409) {
          throw const MessagingRelayException(MessagingRelayFailure.refused);
        }
        rethrow;
      }
    });
  }

  /// Lists accounts linked to this instance's shared-bot Messaging Relay
  /// (`GET /api/messaging/relay`).
  Future<RelayLinksStatus> relayLinks() async {
    final r = await _relayRequest(ProfileDashboardOp.relayLinks);
    return RelayLinksStatus.fromJson(r);
  }

  /// Mints a one-time `/link <code>` command for [platform]
  /// (`POST /api/messaging/relay/{platform}/link`).
  Future<RelayLinkCode> requestRelayLink(String platform) async {
    final trimmed = platform.trim();
    if (trimmed.isEmpty) _fail(WorkspaceFailure.invalid);
    final r = await _relayRequest(
      ProfileDashboardOp.relayRequestLink,
      key: trimmed,
    );
    final code = r['code'];
    final command = r['command'];
    if (code is! String ||
        code.trim().isEmpty ||
        command is! String ||
        command.trim().isEmpty) {
      _fail(WorkspaceFailure.invalid);
    }
    final expiresRaw = r['expires_at'];
    final expiresAt = expiresRaw is String
        ? DateTime.tryParse(expiresRaw)
        : null;
    return RelayLinkCode._(
      this,
      platform: r['platform'] is String && (r['platform'] as String).isNotEmpty
          ? (r['platform'] as String).trim()
          : trimmed,
      code: code.trim(),
      command: command.trim(),
      expiresAt: expiresAt,
      botUrl: parseSafeHttpsUri(r['bot_url']),
    );
  }

  /// Polls whether a minted [RelayLinkCode] is `pending`, `inactive`, or
  /// `refused` (`GET /api/messaging/relay/link/{code}`).
  Future<RelayLinkCodeState> relayLinkState(RelayLinkCode link) async {
    if (link._owner != this) _fail(WorkspaceFailure.mismatch);
    final r = await _relayRequest(
      ProfileDashboardOp.relayLinkState,
      key: link.code,
    );
    return RelayLinkCodeState.fromJson(r);
  }

  /// Unlinks one chat account from the shared-bot Messaging Relay
  /// (`DELETE /api/messaging/relay/{platform}/accounts/{platform_user_id}`).
  Future<void> unlinkRelayAccount(
    String platform,
    String platformUserId,
  ) async {
    final p = platform.trim();
    final uid = platformUserId.trim();
    if (p.isEmpty || uid.isEmpty) _fail(WorkspaceFailure.invalid);
    final r = await _relayRequest(
      ProfileDashboardOp.relayUnlink,
      key: p,
      subkey: uid,
    );
    if (r['unlinked'] != true) _fail(WorkspaceFailure.unavailable);
  }
}
