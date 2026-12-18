// "Show chats that need you first" (PR #478): whether the sessions sidebar
// lifts chats waiting on an approval or an answer to the top of the default
// recent order and says why each one waits. Default OFF. Stored like the
// other NextGen switches and loaded by NextGenPreferences.load.
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ngSidebarAttentionFirstKey = 'nextgen_sidebar_attention_first';

/// Whether waiting chats are listed first with their reason. Default OFF.
final ValueNotifier<bool> nextGenSidebarAttentionFirst = ValueNotifier(false);

bool ngSidebarAttentionFirstEnabled(SharedPreferences prefs) {
  try {
    return prefs.getBool(ngSidebarAttentionFirstKey) ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> ngSetSidebarAttentionFirst(
  SharedPreferences prefs,
  bool value,
) async {
  nextGenSidebarAttentionFirst.value = value;
  await prefs.setBool(ngSidebarAttentionFirstKey, value);
}
