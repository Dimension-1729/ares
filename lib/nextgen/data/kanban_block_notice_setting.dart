// "Warn when Kanban is unavailable" (#546): whether a chat's dock shows the
// line explaining why Kanban card status is not live. Default ON. Stored like
// the other NextGen switches and loaded by NextGenPreferences.load.
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ngKanbanBlockNoticeKey = 'nextgen_kanban_block_notice';

/// Whether chats show the Kanban-unavailable line. Default ON.
final ValueNotifier<bool> nextGenKanbanBlockNotice = ValueNotifier(true);

bool ngKanbanBlockNoticeEnabled(SharedPreferences prefs) {
  try {
    return prefs.getBool(ngKanbanBlockNoticeKey) ?? true;
  } catch (_) {
    return true;
  }
}

Future<void> ngSetKanbanBlockNotice(SharedPreferences prefs, bool value) async {
  nextGenKanbanBlockNotice.value = value;
  await prefs.setBool(ngKanbanBlockNoticeKey, value);
}
