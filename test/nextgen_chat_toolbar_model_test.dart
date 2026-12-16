import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/nextgen/chat_toolbar_selection.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('default, parsing and fixed priority survive restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = NgChatToolbarSelection.forPrefs(prefs);
    expect(store.selected, isEmpty);
    expect(
      NgChatToolbarSelection.parse(['unknown', 'usage', 'find', 'usage']),
      {'find', 'usage'},
    );
    expect(await store.setSelected('voice', true), isTrue);
    expect(await store.setSelected('find', true), isTrue);
    expect(prefs.getStringList(NextGenPreferences.chatToolbarActionsKey), [
      'find',
      'voice',
    ]);
    expect(NgChatToolbarSelection.forPrefs(prefs), same(store));
    expect(NgChatToolbarSelection(prefs).selected, {'find', 'voice'});
    expect(await store.setSelected('unknown', true), isFalse);
  });

  test('writes are serialized; failure rolls back every subscriber', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final pending = Completer<bool>();
    final store = NgChatToolbarSelection(prefs, writer: (_) => pending.future);
    var notifications = 0;
    store.addListener(() => notifications++);
    final first = store.setSelected('wake', true);
    expect(store.selected, {'wake'});
    expect(store.busy, isTrue);
    expect(await store.setSelected('voice', true), isFalse);
    pending.complete(false);
    expect(await first, isFalse);
    expect(store.selected, isEmpty);
    expect(store.busy, isFalse);
    expect(notifications, greaterThanOrEqualTo(2));
    expect(
      prefs.getStringList(NextGenPreferences.chatToolbarActionsKey),
      isNull,
    );
  });

  test('throwing writer restores last confirmed value', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = NgChatToolbarSelection(
      prefs,
      writer: (_) async => throw StateError('offline'),
    );
    expect(await store.setSelected('usage', true), isFalse);
    expect(store.selected, isEmpty);
  });

  test(
    'cold platform lists keep known strings without rewriting on read',
    () async {
      final cold = <Object?>['find', 12, 'usage', 'find', null, 'unknown'];
      expect(NgChatToolbarSelection.parse(cold), {'find', 'usage'});

      SharedPreferences.setMockInitialValues({
        NextGenPreferences.chatToolbarActionsKey: cold,
      });
      final prefs = await SharedPreferences.getInstance();
      expect(NgChatToolbarSelection.forPrefs(prefs).selected, {
        'find',
        'usage',
      });
      expect(prefs.get(NextGenPreferences.chatToolbarActionsKey), cold);
    },
  );

  test(
    'distinct preference identities cannot share a toolbar selection',
    () async {
      SharedPreferences.setMockInitialValues({});
      final first = await SharedPreferences.getInstance();
      final store = NgChatToolbarSelection.forPrefs(first);
      expect(await store.setSelected('history', true), isTrue);
      SharedPreferences.setMockInitialValues({});
      final second = await SharedPreferences.getInstance();
      expect(identical(first, second), isFalse);
      expect(NgChatToolbarSelection.forPrefs(second).selected, isEmpty);
      expect(store.selected, {'history'});
    },
  );
}
