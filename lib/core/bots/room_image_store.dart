// On-device custom image store for group rooms, scoped per connection.
//
// Hermes's hosted-room schema (`tui_gateway/contracts/groups_bot_relay.py`) has
// no image or metadata field on a room, so custom room images live locally in
// SharedPreferences beside the per-connection Pantheon override store
// (`ares.pantheon.<connectionId>`).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/bot_profile_forms.dart';
import '../services/remote_workspace.dart';

/// SharedPreferences key storing per-connection custom room images (PNG data
/// URLs keyed by room id).
String roomImagesPrefsKey(String connectionId) =>
    'ares.room_images.$connectionId';

/// Maximum decoded byte size of a single stored room image (256 KiB).
const int roomImageMaxBytes = 256 * 1024;

/// Maximum number of room images stored for one connection.
const int roomImagesMaxCount = 64;

/// Maximum total decoded byte budget across all stored room images for one
/// connection (2 MiB). Oldest entries are evicted first to stay within budget.
const int roomImagesMaxTotalBytes = 2 * 1024 * 1024;

/// Raised when a normalised room image still exceeds [roomImageMaxBytes].
class RoomImageTooLarge implements Exception {
  const RoomImageTooLarge();
}

/// Manages per-connection, device-only custom images for group rooms.
class RoomImageStore {
  const RoomImageStore._();

  /// Incremented whenever any room image is saved, removed or cleared, so
  /// visible lists (roster, sidebar, room header, settings) refresh live.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void _bumpRevision() {
    revision.value = revision.value + 1;
  }

  /// Reads all valid custom room image data URLs for [connectionId].
  /// Returns an unmodifiable map preserving insertion order (oldest first).
  static Map<String, String> readDataUrls(
    SharedPreferences prefs,
    String connectionId,
  ) {
    final String? raw;
    try {
      raw = prefs.getString(roomImagesPrefsKey(connectionId));
    } on Exception {
      return const {};
    }
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final result = <String, String>{};
      for (final entry in decoded.entries) {
        final key = '${entry.key}'.trim();
        final value = entry.value;
        if (key.isEmpty || value is! String) continue;
        final bytes = DisplayThumbnail.decode(value);
        if (bytes == null ||
            bytes.isEmpty ||
            bytes.length > roomImageMaxBytes) {
          continue;
        }
        result[key] = value;
      }
      return Map<String, String>.unmodifiable(result);
    } on FormatException {
      return const {};
    }
  }

  /// Reads and decodes all custom room images for [connectionId].
  static Map<String, Uint8List> readAll(
    SharedPreferences prefs,
    String connectionId,
  ) {
    final urls = readDataUrls(prefs, connectionId);
    if (urls.isEmpty) return const {};
    final out = <String, Uint8List>{};
    for (final entry in urls.entries) {
      final bytes = DisplayThumbnail.decode(entry.value);
      if (bytes != null && bytes.isNotEmpty) {
        out[entry.key] = bytes;
      }
    }
    return Map<String, Uint8List>.unmodifiable(out);
  }

  /// Reads the custom room image bytes for one [roomId] on [connectionId], or
  /// null when unset or invalid.
  static Uint8List? readBytes(
    SharedPreferences prefs,
    String connectionId,
    String roomId,
  ) {
    final url = readDataUrls(prefs, connectionId)[roomId];
    return url == null ? null : DisplayThumbnail.decode(url);
  }

  /// Saves [dataUrl] (a PNG data URL) for [roomId] on [connectionId].
  ///
  /// Throws [RoomImageTooLarge] if the decoded bytes exceed
  /// [roomImageMaxBytes], or [FormatException] if [dataUrl] is not a valid
  /// image data URL. Enforces [roomImagesMaxCount] and
  /// [roomImagesMaxTotalBytes] by evicting oldest entries first.
  static Future<Uint8List> save(
    SharedPreferences prefs,
    String connectionId,
    String roomId,
    String dataUrl,
  ) async {
    final trimmedRoom = roomId.trim();
    if (trimmedRoom.isEmpty) {
      throw const FormatException('Room id must not be empty');
    }
    final bytes = DisplayThumbnail.decode(dataUrl);
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Invalid room image data URL');
    }
    if (bytes.length > roomImageMaxBytes) {
      throw const RoomImageTooLarge();
    }

    final existing = Map<String, String>.of(readDataUrls(prefs, connectionId));
    // Re-insert at the end so this room is treated as most-recently-updated.
    existing.remove(trimmedRoom);
    existing[trimmedRoom] = dataUrl;

    var totalBytes = 0;
    final sizes = <String, int>{};
    for (final entry in existing.entries) {
      final decoded = entry.key == trimmedRoom
          ? bytes
          : DisplayThumbnail.decode(entry.value);
      final len = decoded?.length ?? 0;
      sizes[entry.key] = len;
      totalBytes += len;
    }

    while ((existing.length > roomImagesMaxCount ||
            totalBytes > roomImagesMaxTotalBytes) &&
        existing.length > 1) {
      final oldestKey = existing.keys.first;
      if (oldestKey == trimmedRoom) break;
      existing.remove(oldestKey);
      totalBytes -= sizes.remove(oldestKey) ?? 0;
    }

    await prefs.setString(
      roomImagesPrefsKey(connectionId),
      jsonEncode(existing),
    );
    _bumpRevision();
    return bytes;
  }

  /// Removes the custom image for [roomId] on [connectionId] (no-op if absent).
  static Future<void> remove(
    SharedPreferences prefs,
    String connectionId,
    String roomId,
  ) async {
    final existing = Map<String, String>.of(readDataUrls(prefs, connectionId));
    if (existing.remove(roomId) == null) return;
    if (existing.isEmpty) {
      await prefs.remove(roomImagesPrefsKey(connectionId));
    } else {
      await prefs.setString(
        roomImagesPrefsKey(connectionId),
        jsonEncode(existing),
      );
    }
    _bumpRevision();
  }

  /// Clears all custom room images for [connectionId].
  static Future<void> clearConnection(
    SharedPreferences prefs,
    String connectionId,
  ) async {
    final key = roomImagesPrefsKey(connectionId);
    if (!prefs.containsKey(key)) return;
    await prefs.remove(key);
    _bumpRevision();
  }
}

/// Picks and normalises a room image using the exact same avatar picker and
/// normalisation pipeline as agent avatars ([pickBotAvatarImage] /
/// [normalizeBotAvatar]). If a 256 px PNG exceeds [roomImageMaxBytes], scales
/// down to 128 px so it stays within the device store's per-image cap.
Future<String?> pickRoomImage({
  Future<String?> Function()? pickAvatarImage,
}) async {
  final dataUrl = await (pickAvatarImage ?? pickBotAvatarImage)();
  if (dataUrl == null) return null;
  final bytes = DisplayThumbnail.decode(dataUrl);
  if (bytes == null || bytes.isEmpty) return null;
  if (bytes.length <= roomImageMaxBytes) return dataUrl;
  final smaller = await normalizeBotAvatar(bytes, edge: 128);
  if (smaller == null) return null;
  final smallerBytes = DisplayThumbnail.decode(smaller);
  if (smallerBytes == null || smallerBytes.length > roomImageMaxBytes) {
    throw const RoomImageTooLarge();
  }
  return smaller;
}
