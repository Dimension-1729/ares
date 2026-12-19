// The agents a chat can @mention: the gateway's roster (`profiles.list`),
// their pictures (`profiles.get_asset`), their Pantheon looks and their live
// activity (`session.active_list`), kept for the composer's `@` picker.
//
// Ordinary chat resolves `@handle` into a message_agent identification note. This
// only lists who can be tagged, with the face and status they wear in Agents.
import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/remote_workspace.dart'
    show BotRoster, BotRosterProfile, DisplayThumbnail;
import '../services/ws_client.dart' show JsonRpcError;
import 'agent_activity.dart';
import 'pantheon.dart';

/// One JSON-RPC call on the chat's gateway; throws on an error reply.
typedef MentionGatewayCall =
    Future<Map<String, dynamic>> Function(
      String method,
      Map<String, dynamic> params,
    );

/// An agent as the `@` picker shows it.
@immutable
class MentionBot {
  const MentionBot({
    required this.profile,
    required this.pantheon,
    this.picture,
    this.canonicalHandle,
  });

  final BotRosterProfile profile;

  /// The god it wears when it has no picture of its own.
  final PantheonLook pantheon;

  /// Its uploaded picture, when that is what Agents shows for it.
  final Uint8List? picture;

  String get name => profile.name;
  final String? canonicalHandle;
  String get handle => canonicalHandle ?? profile.handle;
  String get title => profile.title;

  /// What `@` inserts: the handle the gateway routes (`default` → `hermes`).
  String get insert => '@$handle';

  /// The line under the name: its description, else its model.
  String get subtitle {
    final description = profile.description.trim();
    if (description.isNotEmpty) return description;
    return profile.model.trim();
  }

  AgentActivity activity([AgentActivityBoard? board]) =>
      (board ?? AgentActivityBoard.instance).of(profile.name, [
        profile.canonicalSessionId,
        profile.workerSessionId,
      ]);
}

/// The agents matching what follows `@`, best first: a handle, name or title
/// that starts with [query], then one that contains it. Roster order (most
/// recently active first) breaks ties. A `kind:` query is a reference, never
/// an agent.
List<MentionBot> matchMentionBots(List<MentionBot> bots, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.contains(':') || needle.contains('/')) return const [];
  if (needle.isEmpty) return bots;
  final starts = <MentionBot>[];
  final contains = <MentionBot>[];
  for (final bot in bots) {
    final keys = [
      bot.handle.toLowerCase(),
      bot.name.toLowerCase(),
      bot.title.toLowerCase(),
    ];
    if (keys.any((k) => k.startsWith(needle))) {
      starts.add(bot);
    } else if (keys.any((k) => k.contains(needle))) {
      contains.add(bot);
    }
  }
  return [...starts, ...contains];
}

/// Whether Agents shows [picture] for [profile] rather than its god: a
/// picture wins unless it is the copy Ares itself published (its hash is
/// on the profile).
bool mentionShowsPicture(BotRosterProfile profile, Uint8List? picture) {
  if (picture == null) return false;
  final published = profile.aresMeta['asset_sha'];
  if (published is! String) return true;
  return sha256.convert(picture).toString() != published;
}

/// The roster for one chat's gateway. [refresh] is cheap to call on every
/// keystroke: the roster is reread at most every [maxAge] and the live
/// activity at most every [activityEvery].
class BotMentionDirectory extends ChangeNotifier {
  BotMentionDirectory({
    required this.call,
    required this.connectionId,
    this.exclude,
    AgentActivityBoard? board,
    this.maxAge = const Duration(seconds: 30),
    this.activityEvery = const Duration(seconds: 3),
    DateTime Function()? clock,
  }) : board = board ?? AgentActivityBoard.instance,
       _clock = clock ?? DateTime.now;

  final MentionGatewayCall call;

  /// Names the Pantheon picks this device keeps for a gateway that cannot
  /// store them (`ares.pantheon.<connection>`, as Agents writes them).
  final String connectionId;

  /// The agent this chat already talks to; it is not offered.
  final String? exclude;
  final AgentActivityBoard board;
  final Duration maxAge;
  final Duration activityEvery;
  final DateTime Function() _clock;

  List<BotRosterProfile> _roster = const [];
  final Map<String, Uint8List> _pictures = {};
  final Set<String> _pictureTried = {};
  Map<String, PantheonLook> _local = const {};
  bool _localRead = false;
  DateTime? _rosterAt;
  DateTime? _activityAt;
  Future<void>? _rosterFlight;
  Future<void>? _activityFlight;
  bool _unsupported = false;
  bool _disposed = false;

  /// [bots] sorted once per change: the composer reads it on every keystroke
  /// and rebuild, while it only changes when the roster, a picture or the
  /// local looks change (each of which goes through [_notify]).
  List<MentionBot>? _botsCache;

  /// Whether the roster has been read at least once.
  bool get loaded => _rosterAt != null;

  /// The gateway has no `profiles.list`: only its own `@` rows apply.
  bool get unsupported => _unsupported;

  /// Every agent this chat can tag, most recently active first.
  List<MentionBot> get bots => _botsCache ??= _buildBots();

  List<MentionBot> _buildBots() {
    final skip = exclude?.trim().toLowerCase();
    final rows = [
      for (final profile in _roster)
        if (skip == null || profile.name.toLowerCase() != skip) profile,
    ]..sort((a, b) => b.activity.compareTo(a.activity));
    return List.unmodifiable([
      for (final profile in rows)
        MentionBot(
          profile: profile,
          canonicalHandle:
              profile.name == 'default' &&
                  _roster.any((p) => p.name == 'hermes')
              ? 'default'
              : profile.handle,
          pantheon: _pantheonOf(profile),
          picture: mentionShowsPicture(profile, _pictures[profile.name])
              ? _pictures[profile.name]
              : null,
        ),
    ]);
  }

  /// The roster agent [handle] names, including the agent this chat already
  /// talks to. Matching is the same as [isRosterMention].
  MentionBot? botForHandle(String handle) {
    final needle = handle.trim().toLowerCase();
    if (needle.isEmpty) return null;
    final hermesTaken = _roster.any((profile) => profile.name == 'hermes');
    for (final profile in _roster) {
      final routed = profile.name == 'default' && hermesTaken
          ? 'default'
          : profile.handle;
      if (needle != routed.toLowerCase() &&
          needle != profile.name.toLowerCase()) {
        continue;
      }
      return MentionBot(
        profile: profile,
        canonicalHandle: routed,
        pantheon: _pantheonOf(profile),
        picture: mentionShowsPicture(profile, _pictures[profile.name])
            ? _pictures[profile.name]
            : null,
      );
    }
    return null;
  }

  /// Profile names, for rebuilding mention highlights when the roster arrives
  /// and not on every activity tick.
  String get rosterSignature {
    final names = [for (final profile in _roster) profile.name]..sort();
    return names.join('\n');
  }

  /// Whether [insert] (a gateway `@` row) names an agent on the roster,
  /// including the one this chat already talks to.
  bool isRosterMention(String insert) {
    final text = insert.trim().toLowerCase();
    return _roster.any(
      (p) =>
          text ==
              '@${(p.name == 'default' && _roster.any((r) => r.name == 'hermes') ? 'default' : p.handle).toLowerCase()}' ||
          text == '@${p.name.toLowerCase()}',
    );
  }

  PantheonLook _pantheonOf(BotRosterProfile profile) =>
      PantheonLook.fromMeta(profile.aresMeta) ??
      _local[profile.name] ??
      PantheonLook(
        god: defaultPantheonGod(profile.name, title: profile.title).id,
      );

  /// Rereads whatever is stale. Never throws: a failed read keeps what was
  /// there and is tried again on a later call.
  Future<void> refresh() async {
    if (_disposed || _unsupported) return;
    final now = _clock();
    final rosterAt = _rosterAt;
    final reads = <Future<void>>[];
    if (rosterAt == null || now.difference(rosterAt) >= maxAge) {
      reads.add(
        _rosterFlight ??= _readRoster().whenComplete(() {
          _rosterFlight = null;
        }),
      );
    }
    final activityAt = _activityAt;
    if (activityAt == null || now.difference(activityAt) >= activityEvery) {
      reads.add(
        _activityFlight ??= _readActivity().whenComplete(() {
          _activityFlight = null;
        }),
      );
    }
    if (!_localRead) {
      _localRead = true;
      reads.add(_readLocalPantheon());
    }
    await Future.wait(reads);
  }

  Future<void> _readRoster() async {
    try {
      final raw = await call('profiles.list', const {'include_sessions': true});
      if (_disposed) return;
      final roster = BotRoster.fromJson(raw);
      _roster = roster.profiles;
      _rosterAt = _clock();
      _notify();
      unawaited(_readPictures());
    } catch (e) {
      if (_disposed) return;
      if (_isMissingMethod(e)) {
        _unsupported = true;
        _notify();
      }
      // Otherwise keep what was read; the next refresh tries again.
    }
  }

  Future<void> _readPictures() async {
    for (final profile in _roster) {
      if (_disposed) return;
      if (!profile.hasAvatar || !_pictureTried.add(profile.name)) continue;
      try {
        final raw = await call('profiles.get_asset', {
          'name': profile.name,
          'asset': 'avatar',
        });
        if (_disposed) return;
        final data = raw['data'];
        final bytes = raw['found'] == true && data is String
            ? DisplayThumbnail.decode(data)
            : null;
        if (bytes != null) {
          _pictures[profile.name] = bytes;
          _notify();
        }
      } catch (e) {
        if (_isMissingMethod(e)) return;
        // One missing picture: the god shows instead.
      }
    }
  }

  Future<void> _readActivity() async {
    try {
      final result = await call('session.active_list', const {});
      _activityAt = _clock();
      if (_disposed) return;
      board.setLiveSessions(AgentActivityBoard.parseActiveList(result));
    } catch (_) {
      // An older gateway: ask again only after the roster's own interval.
      _activityAt = _clock().add(maxAge - activityEvery);
    }
  }

  Future<void> _readLocalPantheon() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(
        'ares.pantheon.$connectionId',
      );
      if (raw == null || _disposed) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final looks = <String, PantheonLook>{};
      for (final entry in decoded.entries) {
        final look = PantheonLook.fromMeta(entry.value);
        if (look != null) looks['${entry.key}'] = look;
      }
      _local = looks;
      _notify();
    } on Object {
      // No store or a damaged entry: the gateway's looks still show.
    }
  }

  static bool _isMissingMethod(Object error) {
    if (error is JsonRpcError && error.code == -32601) return true;
    final text = '$error'.toLowerCase();
    return text.contains('-32601') ||
        text.contains('method not found') ||
        text.contains('unknown method');
  }

  void _notify() {
    _botsCache = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
