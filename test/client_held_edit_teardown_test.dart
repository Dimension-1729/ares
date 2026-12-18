// Navigator teardown disposes the edit dialog's route without resolving
// showDialog's Future; the edit-lock release must not live in that Future.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/ng_migration_d2_wire_transport.dart';
import 'support/pump_chat_updates.dart' show mockChatImageRecovery;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockChatImageRecovery();
    final old = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = old);
  });

  testWidgets('edit-dialog teardown without a pop releases the edit lock', (
    tester,
  ) async {
    final server = (await tester.runAsync(BindingServer.start))!
      ..creates = 1;
    final h = WireChat(tester, server);
    addTearDown(() async {
      await h.close();
      await tester.runAsync(server.close);
    });
    await h.mount();
    // Park the queue so the held row stays queued while its dialog is open.
    h.chat.enqueue('later');
    h.chat.setLocalQueuePaused(true);
    await wirePump(tester);
    expect(h.chat.queued.map((q) => q.text), ['later']);

    await tester.tap(find.byTooltip('Edit unsent prompt').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final rowKey = h.chat.queued.single.key;
    expect(h.chat.editingLocalKey, rowKey);

    // Tear down the route hosting the dialog without popping the dialog:
    // showDialog's Future never resolves, so a finally there never runs.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(
      h.chat.editingLocalKey,
      isNull,
      reason: 'a stranded lock skips this row in every later drain',
    );
  });
}
