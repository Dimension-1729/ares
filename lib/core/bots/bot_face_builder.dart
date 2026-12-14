// Shared avatar, Pantheon look and activity helpers for agents so the
// standalone Agents screen and the sessions sidebar render identical faces.
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/bot_profile_forms.dart';
import '../services/remote_workspace.dart';
import 'agent_activity.dart';
import 'pantheon.dart';

/// SharedPreferences key storing per-device Pantheon overrides for a connection
/// whose gateway cannot store `ui_meta['ares']`.
String botPantheonPrefsKey(String connectionId) =>
    'ares.pantheon.$connectionId';

/// Loads locally stored Pantheon looks for [connectionId]. Returns an empty
/// map when storage is absent or unreadable.
Map<String, PantheonLook> readLocalPantheonLooks(
  SharedPreferences prefs,
  String connectionId,
) {
  final String? raw;
  try {
    raw = prefs.getString(botPantheonPrefsKey(connectionId));
  } on Exception {
    return const {};
  }
  if (raw == null) return const {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return const {};
    final looks = <String, PantheonLook>{};
    for (final entry in decoded.entries) {
      final look = PantheonLook.fromMeta(entry.value);
      if (look != null) looks['${entry.key}'] = look;
    }
    return Map<String, PantheonLook>.unmodifiable(looks);
  } on FormatException {
    return const {};
  }
}

/// The agent's god: the one stored on its profile, else the one kept on this
/// device, else the one its title or name gives it.
PantheonLook botPantheonLook(
  BotRosterProfile bot, [
  Map<String, PantheonLook> localPantheon = const {},
]) =>
    PantheonLook.fromMeta(bot.aresMeta) ??
    localPantheon[bot.name] ??
    PantheonLook(god: defaultPantheonGod(bot.name, title: bot.title).id);

/// A picture wins over the god unless it is the copy Ares itself published for
/// other apps (its hash is in the record): then someone uploading a different
/// picture elsewhere shows up here too.
bool botShowsPicture(BotRosterProfile bot, Uint8List? picture) {
  if (picture == null) return false;
  final published = bot.aresMeta['asset_sha'];
  if (published is! String) return true;
  return sha256.convert(picture).toString() != published;
}

/// Live activity for [bot] from [AgentActivityBoard.instance].
AgentActivity botActivityOf(
  BotRosterProfile bot, {
  AgentActivityBoard? board,
}) => (board ?? AgentActivityBoard.instance).of(bot.name, [
  bot.canonicalSessionId,
  bot.workerSessionId,
  for (final session in bot.sessions) session.id,
]);

/// One-line summary of [bot]: its short role (when brief) and its model.
String botAgentLine(BotRosterProfile bot, {required String noModelLabel}) {
  final role = bot.description.trim();
  return [
    if (role.isNotEmpty && role.length <= 28) role,
    bot.model.isNotEmpty ? bot.model : noModelLabel,
  ].join(' · ');
}

/// Renders [bot]'s face at [size] with its live [AgentActivityHalo]: uploaded
/// picture when present (and not Ares's own published medallion copy), else its
/// Pantheon medallion.
Widget buildBotFace(
  BotRosterProfile bot,
  double size, {
  Uint8List? picture,
  Map<String, PantheonLook> localPantheon = const {},
  Key? faceKey,
  AgentActivity? activityOverride,
  AgentActivityBoard? activityBoard,
}) => ListenableBuilder(
  listenable: activityBoard ?? AgentActivityBoard.instance,
  builder: (context, _) {
    final activity =
        activityOverride ?? botActivityOf(bot, board: activityBoard);
    if (botShowsPicture(bot, picture)) {
      final look = botAppearance(bot.name, bot.look);
      return AgentActivityHalo(
        activity: activity,
        size: size,
        child: BotFace(
          key: faceKey,
          name: bot.name,
          shape: 'circle',
          color: look.color,
          image: picture,
          size: size,
        ),
      );
    }
    final look = botPantheonLook(bot, localPantheon);
    return PantheonMedallion(
      key: faceKey,
      god: pantheonGod(look.god) ?? pantheonGods.first,
      tone: look.tone,
      size: size,
      activity: activity,
    );
  },
);
