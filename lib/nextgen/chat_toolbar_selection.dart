import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nextgen_preferences.dart';

/// Stable priority for both the Settings rows and the chat's icon budget.
abstract final class NgChatToolbarAction {
  static const find = 'find';
  static const files = 'files';
  static const wake = 'wake';
  static const voice = 'voice';
  static const palette = 'app-command-palette';
  static const browser = 'browser';
  static const queue = 'queue';
  static const workers = 'workers';
  static const history = 'history';
  static const usage = 'usage';
  static const ordered = [
    find,
    files,
    wake,
    voice,
    palette,
    browser,
    queue,
    workers,
    history,
    usage,
  ];
}

/// One observable preference per SharedPreferences identity, not per screen.
class NgChatToolbarSelection extends ChangeNotifier {
  NgChatToolbarSelection(
    this.prefs, {
    Future<bool> Function(List<String>)? writer,
  }) : _writer =
           writer ??
           ((ids) => prefs.setStringList(
             NextGenPreferences.chatToolbarActionsKey,
             ids,
           )),
       _confirmed = parse(prefs.get(NextGenPreferences.chatToolbarActionsKey)) {
    _selected = _confirmed;
  }

  static final _stores = Expando<NgChatToolbarSelection>();
  static NgChatToolbarSelection forPrefs(SharedPreferences prefs) =>
      _stores[prefs] ??= NgChatToolbarSelection(prefs);

  static Set<String> parse(Object? raw) {
    if (raw is! List) return const {};
    return Set.unmodifiable(
      raw.whereType<String>().where(NgChatToolbarAction.ordered.contains),
    );
  }

  final SharedPreferences prefs;
  final Future<bool> Function(List<String>) _writer;
  late Set<String> _selected;
  Set<String> _confirmed;
  bool busy = false;

  Set<String> get selected => _selected;

  Future<bool> setSelected(String id, bool value) async {
    if (busy || !NgChatToolbarAction.ordered.contains(id)) return false;
    if (_selected.contains(id) == value) return true;
    busy = true;
    _selected = Set.unmodifiable({
      ..._confirmed.where((entry) => entry != id),
      if (value) id,
    });
    notifyListeners();
    try {
      final ok = await _writer([
        for (final entry in NgChatToolbarAction.ordered)
          if (_selected.contains(entry)) entry,
      ]);
      if (ok) {
        _confirmed = _selected;
        return true;
      }
    } catch (_) {
      // The persisted selection is restored below, and the caller reports it.
    } finally {
      // Some SharedPreferences adapters change their cache before returning
      // false. Restore the last confirmed value rather than showing a phantom.
      if (_confirmed != _selected) {
        final raw = prefs.get(NextGenPreferences.chatToolbarActionsKey);
        if (!setEquals(parse(raw), _confirmed)) {
          try {
            if (_confirmed.isEmpty) {
              await prefs.remove(NextGenPreferences.chatToolbarActionsKey);
            } else {
              await prefs
                  .setStringList(NextGenPreferences.chatToolbarActionsKey, [
                    for (final entry in NgChatToolbarAction.ordered)
                      if (_confirmed.contains(entry)) entry,
                  ]);
            }
          } catch (_) {
            // Caller sees failure; a broken device store cannot be promised.
          }
        }
        _selected = _confirmed;
      }
      busy = false;
      notifyListeners();
    }
    return false;
  }
}
