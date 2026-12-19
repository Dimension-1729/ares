import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/models/attachment_draft.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/nextgen/data/chat_controller.dart';
import 'package:hermes_android/nextgen/data/nextgen_gateway.dart';
import 'package:hermes_android/nextgen/ui/composer_primitives.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/kanban_dock_review_harness.dart';

class HeldChat extends NgChatController {
  HeldChat(super.gateway, String id) : super(sessionId: id);
  final receipt = Completer<bool>();
  int sends = 0;
  final submissions = <String?>[];

  @override
  Future<bool> send(
    String text, {
    List<AttachmentDraft> attachments = const [],
    String? composerImageText,
    String? submissionId,
    String? display,
    bool hidden = false,
    WorkspaceTarget? fleetTarget,
    Map<String, Object> promptParams = const {},
  }) {
    sends++;
    submissions.add(submissionId);
    return receipt.future;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final accepted in [true, false]) {
    testWidgets('normal send receipt=$accepted controls keyboard and draft', (
      tester,
    ) async {
      final gateway = NextGenGateway(ngDockConnection());
      final chat = HeldChat(gateway, 'chat-a');
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(ngDockApp(prefs, gateway, chat));
      await dockSettle(tester);
      final field = find.byKey(const ValueKey('ng-composer-field'));
      await tester.enterText(field, 'A deliberate message');
      await tester.pump();
      final editor = tester.widget<TextField>(field);
      expect(editor.focusNode!.hasFocus, isTrue);
      await tester.tap(find.byType(NgComposerSendButton));
      await tester.pump();
      expect(chat.sends, 1);
      expect(editor.focusNode!.hasFocus, isTrue);
      // The composer hands the message off at once, before the receipt.
      expect(editor.controller!.text, isEmpty);
      chat.receipt.complete(accepted);
      await dockSettle(tester);
      expect(editor.focusNode!.hasFocus, !accepted);
      expect(editor.controller!.text, accepted ? '' : 'A deliberate message');
      if (!accepted) {
        await tester.tap(find.byType(NgComposerSendButton));
        await dockSettle(tester);
        expect(chat.submissions, hasLength(2));
        expect(chat.submissions.first, isNotNull);
        expect(chat.submissions.last, chat.submissions.first);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      chat.dispose();
      gateway.dispose();
    });
  }

  testWidgets('old accepted send cannot close replacement chat keyboard', (
    tester,
  ) async {
    final gateway = NextGenGateway(ngDockConnection());
    final old = HeldChat(gateway, 'chat-a');
    final next = HeldChat(gateway, 'chat-b');
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ngDockApp(prefs, gateway, old));
    await dockSettle(tester);
    final field = find.byKey(const ValueKey('ng-composer-field'));
    await tester.enterText(field, 'old message');
    await tester.pump();
    await tester.tap(find.byType(NgComposerSendButton));
    await tester.pump();
    await tester.pumpWidget(ngDockApp(prefs, gateway, next));
    await dockSettle(tester);
    await tester.enterText(field, 'new draft');
    old.receipt.complete(true);
    await dockSettle(tester);
    final editor = tester.widget<TextField>(field);
    expect(editor.focusNode!.hasFocus, isTrue);
    expect(editor.controller!.text, 'new draft');
    await tester.pumpWidget(const SizedBox.shrink());
    old.dispose();
    next.dispose();
    gateway.dispose();
  });
}
