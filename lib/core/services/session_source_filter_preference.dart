import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Incremented whenever per-connection excluded session sources change so open
/// session browsers re-read their filter live.
final ValueNotifier<int> sessionSourceFilterChanges = ValueNotifier(0);

String excludedSessionSourcesKey(String scopeKey) =>
    'excluded_session_sources_$scopeKey';

Set<String> readExcludedSessionSources(
  SharedPreferences prefs,
  String scopeKey,
) {
  final raw = prefs.getStringList(excludedSessionSourcesKey(scopeKey));
  if (raw == null || raw.isEmpty) return const <String>{};
  return raw.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
}

Future<void> saveExcludedSessionSources(
  SharedPreferences prefs,
  String scopeKey,
  Set<String> excluded,
) async {
  final sorted = excluded.toList()..sort();
  await prefs.setStringList(excludedSessionSourcesKey(scopeKey), sorted);
  sessionSourceFilterChanges.value++;
}
