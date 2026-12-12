// Deliberately uses only the c1b74aee public app API so the same regression can
// run against the pre-consumer app, not merely fail on missing new DTO classes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';
import 'support/room_contract_fixture.dart';

void main() {
  testWidgets('native room Kanban provenance reaches the ordinary REST dock', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final fixture = RoomContractFixture();
    final gateway = RoomContractGateway(fixture);
    final http = RoomContractHttp(fixture);
    final owner = roomContractOwner(gateway, http);
    addTearDown(owner.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: nextGenTheme(Brightness.dark, NextGenLook.instance),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BotRoomScreen(
          owner: owner,
          route: owner.route(),
          connection: botsReviewConnection,
          room: RoomSummary.fromJson(gateway.state['room'] as Map),
        ),
      ),
    );
    await botsShown(
      tester,
      find.byKey(const Key('room-working-agents-toggle')),
    );
    await botsStep(tester, 12);
    final linked = fixture.cards.singleWhere(
      (card) => card['id'] == fixture.taskId,
    );
    expect(find.text(linked['title'] as String), findsOneWidget);
    expect(http.boardReads, 1);
    final unrelated = fixture.cards.singleWhere(
      (card) => card['id'] != fixture.taskId,
    );
    expect(find.text(unrelated['title'] as String), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await botsStep(tester, 2);
  });
}
