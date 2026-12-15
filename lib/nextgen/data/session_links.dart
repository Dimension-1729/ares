// Workstream session links in replies (#498): `@session:<id>` chips and
// `conduit://session/<id>?profile=<p>` links, as Hermes Bot Mode posts them.
//
// Links only ever open a session on the connection and profile the chat is
// already on. A link naming another profile is refused with a message; the
// app never switches connection or profile for it.
import 'package:flutter/foundation.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/dashboard_api_client.dart';
import '../../core/services/server_profile_switcher.dart';
import 'history_rows.dart' show ngDecodeHistory;

/// Whether `@session:` chips and `conduit://session/` links in replies are
/// tappable. Default ON; off renders them as before (plain text / an inert
/// link). Loaded at startup by `NextGenPreferences.load`.
final ValueNotifier<bool> nextGenSessionLinksInChat = ValueNotifier(true);

abstract final class NgSessionLinksPreference {
  static const storageKey = 'nextgen_session_links_in_chat';

  static bool read(SharedPreferences prefs) {
    try {
      final raw = prefs.get(storageKey);
      return raw is bool ? raw : true;
    } catch (_) {
      return true;
    }
  }

  static void loadFromPrefs(SharedPreferences prefs) {
    nextGenSessionLinksInChat.value = read(prefs);
  }

  static Future<void> set(SharedPreferences prefs, bool value) async {
    nextGenSessionLinksInChat.value = value;
    try {
      await prefs.setBool(storageKey, value);
    } catch (_) {
      // The choice still holds for this run if storage fails.
    }
  }
}

const _maxSessionIdChars = 128;
final _sessionIdPattern = RegExp(r'^[A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*$');

/// A session id or profile name safe to put in a request path.
bool ngValidSessionLinkId(String id) =>
    id.length <= _maxSessionIdChars && _sessionIdPattern.hasMatch(id);

/// A parsed session link: the session id and the profile it names, if any.
typedef NgSessionLink = ({String id, String? profile});

const _linkPrefix = 'conduit://session/';

/// Parses `conduit://session/<id>[?profile=<name>]`. Anything else (other
/// schemes or hosts, user info, ports, fragments, extra path segments, dot
/// segments, unknown or repeated query keys, malformed ids) is null.
NgSessionLink? ngParseSessionLink(String? href) {
  if (href == null || !href.startsWith(_linkPrefix)) return null;
  final rest = href.substring(_linkPrefix.length);
  final query = rest.indexOf('?');
  final rawId = query < 0 ? rest : rest.substring(0, query);
  // Checked on the raw text: Uri parsing would fold `../x` into `x`.
  if (!ngValidSessionLinkId(rawId)) return null;
  final uri = Uri.tryParse(href);
  if (uri == null ||
      uri.scheme != 'conduit' ||
      uri.host != 'session' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      uri.hasFragment ||
      uri.pathSegments.length != 1 ||
      uri.pathSegments.single != rawId ||
      uri.queryParametersAll.keys.any((key) => key != 'profile') ||
      (uri.queryParametersAll['profile']?.length ?? 0) > 1) {
    return null;
  }
  final profile = uri.queryParameters['profile'];
  if (profile != null && !ngValidSessionLinkId(profile)) return null;
  return (id: rawId, profile: profile);
}

/// Whether a link's [linkProfile] is the profile this chat is on. No profile
/// in the link means "here"; `default` is the gateway's unnamed profile.
bool ngSessionLinkProfileMatches(String? linkProfile, String? current) {
  String slot(String? p) => normalizeServerProfile(p) ?? 'default';
  return linkProfile == null || slot(linkProfile) == slot(current);
}

/// Turns `@session:<id>` into a `conduit://session/<id>` link. Not inside
/// words or e-mail-like text (`person@session:x`), never inside code.
class NgSessionChipSyntax extends md.InlineSyntax {
  NgSessionChipSyntax()
    : super(r'@session:([A-Za-z0-9_-]+(?:\.[A-Za-z0-9_-]+)*)');

  static final _wordBefore = RegExp(r'[A-Za-z0-9_@]');

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    startMatchPos ??= parser.pos;
    final match = pattern.matchAsPrefix(parser.source, startMatchPos);
    if (match == null) return false;
    final id = match[1]!;
    if (!ngValidSessionLinkId(id) ||
        (match.start > 0 &&
            _wordBefore.hasMatch(parser.source[match.start - 1]))) {
      return false;
    }
    parser.writeText();
    parser.addNode(
      md.Element.text('a', match[0]!)..attributes['href'] = '$_linkPrefix$id',
    );
    parser.consume(match[0]!.length);
    return true;
  }

  @override
  bool onMatch(md.InlineParser parser, Match match) => true;
}

/// What the gateway says about a linked session before opening it.
enum NgSessionLinkAvailability {
  /// It has messages to show: open it.
  available,

  /// Unknown to the gateway, or hidden with nothing served yet (a running
  /// workstream the gateway keeps hidden): say it is not available yet.
  notAvailable,

  /// Could not be checked (offline, server error): open it anyway and let
  /// the chat show its own load error and retry.
  unknown,
}

/// Asks for one message of [id] on the current profile, the same history
/// channel the chat then loads from (`GET /api/sessions/{id}/messages`).
Future<NgSessionLinkAvailability> ngCheckSessionLink(
  DashboardApiClient api,
  String id,
) async {
  try {
    final rows = await ngDecodeHistory(
      await api.getMessagesBytes(id, limit: 1, latest: true),
    );
    return rows.isEmpty
        ? NgSessionLinkAvailability.notAvailable
        : NgSessionLinkAvailability.available;
  } on DashboardRequestException catch (e) {
    return e.statusCode == 404 || e.statusCode == 403 || e.statusCode == 410
        ? NgSessionLinkAvailability.notAvailable
        : NgSessionLinkAvailability.unknown;
  } catch (_) {
    return NgSessionLinkAvailability.unknown;
  }
}
