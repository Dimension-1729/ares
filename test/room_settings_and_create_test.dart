import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hermes_android/core/bots/room_image_store.dart';
import 'package:hermes_android/core/screens/bots_screen.dart';
import 'package:hermes_android/core/screens/room_settings_screen.dart';
import 'package:hermes_android/core/services/remote_workspace.dart';
import 'package:hermes_android/l10n/app_localizations.dart';
import 'package:hermes_android/nextgen/nextgen_preferences.dart';
import 'package:hermes_android/nextgen/theme/nextgen_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/bots_review_fixture.dart';

const _customImageUrl = 'data:image/png;base64,$botsFixturePng';

Widget _settingsHarness(
  RemoteWorkspaceOwner owner,
  RoomSummary room, {
  Locale? locale,
  double textScale = 1.0,
  Future<String?> Function()? pickAvatarImage,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: RoomSettingsScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: room,
    pickAvatarImage: pickAvatarImage,
  ),
);

Widget _roomHarness(
  RemoteWorkspaceOwner owner,
  RoomSummary room, {
  Future<String?> Function()? pickAvatarImage,
}) => MaterialApp(
  theme: nextGenTheme(Brightness.light, NextGenLook.instance),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: BotRoomScreen(
    owner: owner,
    route: owner.route(),
    connection: botsReviewConnection,
    room: room,
    pickAvatarImage: pickAvatarImage,
  ),
);

RoomSummary _opsRoom() => RoomSummary.fromJson({
  'room_id': 'room-ops',
  'name': 'Ops Room',
  'members': [
    {
      'member_id': 'workbot',
      'profile': 'workbot',
      'handle': 'workbot',
      'target': {'kind': 'local', 'profile': 'workbot'},
    },
    {
      'member_id': 'researchbot',
      'profile': 'researchbot',
      'handle': 'researchbot',
      'target': {'kind': 'local', 'profile': 'researchbot'},
    },
  ],
  'revision': 3,
});

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CreateRoomSheet', () {
    testWidgets(
      'live medallion preview updates, sends groups.create only when context empty',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          botsReviewApp(
            owner,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            pickAvatarImage: () async => _customImageUrl,
          ),
        );
        await botsShown(tester, find.text('WorkBot'));

        await tester.tap(find.text('Rooms'));
        await botsStep(tester, 2);
        await botsShown(tester, find.text('Ops Room'));
        await tester.tap(find.textContaining('Create room'));
        await botsShown(tester, find.byKey(const Key('room-create-name')));
        await botsStep(tester);

        final preview = find.byKey(const Key('room-image-preview'));
        // Initially 0 members -> empty room medallion.
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('room-medallion-empty')),
          ),
          findsOneWidget,
        );

        // Ticking WorkBot updates the live medallion preview to 1 face.
        final workChip = find.widgetWithText(FilterChip, 'WorkBot');
        await tester.ensureVisible(workChip);
        await tester.tap(workChip);
        await tester.pump();
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('room-medallion-slot-0')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('room-medallion-slot-1')),
          ),
          findsNothing,
        );

        // Choose custom image -> preview switches to custom image and shows
        // "Use member faces" and the device-only note.
        final chooseBtn = find.byKey(const Key('room-image-choose'));
        await tester.ensureVisible(chooseBtn);
        await tester.tap(chooseBtn);
        await botsStep(tester, 2);
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('room-medallion-custom-image')),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('room-image-reset')), findsOneWidget);
        expect(find.text('This image is kept on this device.'), findsOneWidget);

        // Reset back to member faces.
        await tester.tap(find.byKey(const Key('room-image-reset')));
        await tester.pump();
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('room-medallion-custom-image')),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: preview,
            matching: find.byKey(const Key('room-medallion-slot-0')),
          ),
          findsOneWidget,
        );

        // Enter room name without touching Room context -> only groups.create.
        await tester.enterText(
          find.byKey(const Key('room-create-name')),
          'Plain Room',
        );
        await tester.pump();
        final submit = find.byKey(const Key('room-create-submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await botsStep(tester);

        expect(api.named('groups.create').length, 1);
        expect(api.named('groups.context'), isEmpty);
      },
    );

    testWidgets(
      'sends groups.create then groups.context when context is filled in and saves custom image',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          botsReviewApp(
            owner,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            pickAvatarImage: () async => _customImageUrl,
          ),
        );
        await botsShown(tester, find.text('WorkBot'));
        await tester.tap(find.text('Rooms'));
        await botsStep(tester, 2);
        await botsShown(tester, find.text('Ops Room'));
        await tester.tap(find.textContaining('Create room'));
        await botsShown(tester, find.byKey(const Key('room-create-name')));
        await botsStep(tester);

        await tester.tap(find.byKey(const Key('room-image-choose')));
        await botsStep(tester, 2);
        await tester.enterText(
          find.byKey(const Key('room-create-name')),
          'Release Room',
        );
        final workChip = find.widgetWithText(FilterChip, 'WorkBot');
        await tester.ensureVisible(workChip);
        await tester.tap(workChip);
        final researchChip = find.widgetWithText(FilterChip, 'ResearchBot');
        await tester.ensureVisible(researchChip);
        await tester.tap(researchChip);
        await tester.pump();

        // Expand collapsed Room context and fill in purpose, notes, Lead.
        final toggle = find.byKey(const Key('room-create-context-toggle'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();

        await tester.enterText(
          find.byKey(const Key('room-context-purpose')),
          'Coordinate 5.3.0',
        );
        await tester.enterText(
          find.byKey(const Key('room-context-notes')),
          'Keep changes small',
        );
        final leadChip = find.byKey(const Key('room-routing-lead'));
        await tester.ensureVisible(leadChip);
        await tester.tap(leadChip);
        await tester.pump();

        final submit = find.byKey(const Key('room-create-submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await botsStep(tester);

        expect(api.named('groups.create').length, 1);
        final ctxCall = api.named('groups.context').single;
        expect(ctxCall.params['room_id'], 'room-release-room');
        expect(ctxCall.params['purpose'], 'Coordinate 5.3.0');
        expect(ctxCall.params['notes'], 'Keep changes small');
        expect(ctxCall.params['routing'], 'lead');
        expect(ctxCall.params['lead_member_id'], 'workbot');
        expect(ctxCall.params['event_id'], isA<String>());
        expect((ctxCall.params['event_id'] as String), isNotEmpty);

        // Custom image was persisted on device for this connection + room id.
        final prefs = await SharedPreferences.getInstance();
        expect(
          RoomImageStore.readBytes(
            prefs,
            botsReviewConnection.id,
            'room-release-room',
          ),
          base64Decode(botsFixturePng),
        );
      },
    );

    testWidgets(
      'keeps created room, opens it and shows error when groups.context fails',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway()
          ..failNextRoomContext = 'Context store temporarily unavailable';
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          botsReviewApp(
            owner,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          ),
        );
        await botsShown(tester, find.text('WorkBot'));
        await tester.tap(find.text('Rooms'));
        await botsStep(tester, 2);
        await botsShown(tester, find.text('Ops Room'));
        await tester.tap(find.textContaining('Create room'));
        await botsShown(tester, find.byKey(const Key('room-create-name')));
        await botsStep(tester);

        await tester.enterText(
          find.byKey(const Key('room-create-name')),
          'Fallback Room',
        );
        final workChip = find.widgetWithText(FilterChip, 'WorkBot');
        await tester.ensureVisible(workChip);
        await tester.tap(workChip);
        await tester.pump();

        final ctxToggle = find.byKey(const Key('room-create-context-toggle'));
        await tester.ensureVisible(ctxToggle);
        await tester.tap(ctxToggle);
        await tester.pump();
        final purposeField = find.byKey(const Key('room-context-purpose'));
        await tester.ensureVisible(purposeField);
        await tester.enterText(purposeField, 'Important goal');

        final submit = find.byKey(const Key('room-create-submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await botsStep(tester, 12);

        // Room was created, opened in BotRoomScreen, and the context error is shown.
        expect(api.rooms.containsKey('room-fallback-room'), isTrue);
        expect(find.byType(BotRoomScreen), findsOneWidget);
        expect(find.byKey(const Key('room-initial-banner')), findsOneWidget);
        expect(
          find.textContaining('Context store temporarily unavailable'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'CreateRoomSheet renders at 320 px, 2.0 text scale, and Arabic RTL without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prev);

        await tester.pumpWidget(
          MaterialApp(
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: CreateRoomSheet(
                roster: const [
                  BotRosterProfile(
                    name: 'workbot',
                    path: '/home/bots/workbot',
                    isDefault: false,
                    displayName: 'WorkBot',
                  ),
                  BotRosterProfile(
                    name: 'researchbot',
                    path: '/home/bots/researchbot',
                    isDefault: false,
                    displayName: 'ResearchBot',
                  ),
                ],
                onCreate: (_) async => null,
              ),
            ),
          ),
        );
        await tester.pump();
        final toggle = find.byKey(const Key('room-create-context-toggle'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
        expect(errors, isEmpty);
      },
    );
  });

  group('RoomSettingsScreen', () {
    testWidgets(
      'rename, custom image, context with every routing value + lead picker',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          _settingsHarness(
            owner,
            _opsRoom(),
            pickAvatarImage: () async => _customImageUrl,
          ),
        );
        await botsShown(tester, find.byKey(const Key('room-settings-name')));

        // 1) Custom image choose + reset.
        await tester.tap(find.byKey(const Key('room-image-choose')));
        await botsStep(tester, 3);
        expect(
          find.byKey(const Key('room-medallion-custom-image')),
          findsOneWidget,
        );
        final prefs = await SharedPreferences.getInstance();
        expect(
          RoomImageStore.readBytes(prefs, botsReviewConnection.id, 'room-ops'),
          isNotNull,
        );
        await tester.tap(find.byKey(const Key('room-image-reset')));
        await botsStep(tester, 3);
        expect(
          RoomImageStore.readBytes(prefs, botsReviewConnection.id, 'room-ops'),
          isNull,
        );

        // 2) Rename.
        await tester.enterText(
          find.byKey(const Key('room-settings-name')),
          'Ops HQ',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('room-settings-name-save')));
        await botsStep(tester, 4);
        final renameCall = api.named('groups.rename').single;
        expect(renameCall.params['room_id'], 'room-ops');
        expect(renameCall.params['name'], 'Ops HQ');
        expect((renameCall.params['event_id'] as String), isNotEmpty);

        // 3) Context: loaded current value "Ship v5", shows next-message hint.
        expect(find.text('Ship v5'), findsOneWidget);
        expect(
          find.text('Members see these changes from the next message.'),
          findsOneWidget,
        );

        // 3a) Save with routing = everyone.
        await tester.enterText(
          find.byKey(const Key('room-context-purpose')),
          'Ship 5.3.0',
        );
        await tester.enterText(
          find.byKey(const Key('room-context-notes')),
          'Be concise',
        );
        final saveCtx = find.byKey(const Key('room-settings-context-save'));
        await tester.ensureVisible(saveCtx);
        await tester.tap(saveCtx);
        await botsStep(tester, 4);

        var ctxCalls = api.named('groups.context').toList();
        expect(ctxCalls.last.params['routing'], 'everyone');
        expect(ctxCalls.last.params['purpose'], 'Ship 5.3.0');
        expect(ctxCalls.last.params['notes'], 'Be concise');

        // 3b) Switch to Lead, pick ResearchBot via lead picker, save.
        await tester.ensureVisible(find.byKey(const Key('room-routing-lead')));
        await tester.tap(find.byKey(const Key('room-routing-lead')));
        await tester.pump();
        final leadPicker = find.byKey(const Key('room-routing-lead-picker'));
        expect(leadPicker, findsOneWidget);
        await tester.ensureVisible(leadPicker);
        await tester.tap(leadPicker);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(Scrollable).last,
            matching: find.text('ResearchBot'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(saveCtx);
        await tester.tap(saveCtx);
        await botsStep(tester, 4);

        ctxCalls = api.named('groups.context').toList();
        expect(ctxCalls.last.params['routing'], 'lead');
        expect(ctxCalls.last.params['lead_member_id'], 'researchbot');

        // 3c) Switch to Auto, save.
        await tester.ensureVisible(find.byKey(const Key('room-routing-auto')));
        await tester.tap(find.byKey(const Key('room-routing-auto')));
        await tester.pump();
        expect(find.byKey(const Key('room-routing-lead-picker')), findsNothing);
        await tester.ensureVisible(saveCtx);
        await tester.tap(saveCtx);
        await botsStep(tester, 4);

        ctxCalls = api.named('groups.context').toList();
        expect(ctxCalls.last.params['routing'], 'auto');
        expect(ctxCalls.last.params.containsKey('lead_member_id'), isFalse);
      },
    );

    testWidgets(
      'members update carries expected_revision, surfaces busy refusal, reloads on revision conflict',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway()..roomBusy = true;
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(_settingsHarness(owner, _opsRoom()));
        await botsShown(
          tester,
          find.byKey(const Key('room-settings-members-section')),
        );

        // Untick researchbot while room is busy -> server refuses with message.
        final researchChip = find.byKey(
          const Key('room-member-chip-researchbot'),
        );
        await tester.ensureVisible(researchChip);
        await tester.tap(researchChip);
        await tester.pump();

        final saveMembers = find.byKey(const Key('room-settings-members-save'));
        await tester.ensureVisible(saveMembers);
        await tester.tap(saveMembers);
        await botsStep(tester, 4);

        final firstCall = api.named('groups.members.update').single;
        expect(firstCall.params['expected_revision'], 3);
        expect(
          find.text(
            'Finish the current Group Chat work before editing members.',
          ),
          findsOneWidget,
        );

        // Now idle the room, but bump its revision behind our back -> conflict reload!
        api.roomBusy = false;
        api.bumpRoomRevision('room-ops', name: 'Ops Room v4');
        await tester.tap(saveMembers);
        await botsStep(tester, 6);

        expect(
          find.text('This room changed. Reloaded the latest settings.'),
          findsOneWidget,
        );
        // Reloaded state shows the new name and revision (4).
        expect(find.text('Ops Room v4'), findsOneWidget);

        // Now untick researchbot again and save -> sends expected_revision: 4 and succeeds!
        await tester.ensureVisible(researchChip);
        await tester.tap(researchChip);
        await tester.pump();
        await tester.ensureVisible(saveMembers);
        await tester.tap(saveMembers);
        await botsStep(tester, 4);

        final calls = api.named('groups.members.update').toList();
        expect(calls.last.params['expected_revision'], 4);
        expect((calls.last.params['members'] as List).length, 1);
      },
    );

    testWidgets(
      'disband asks permanent confirmation, drops device image, and leaves BotRoomScreen',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        await RoomImageStore.save(
          prefs,
          botsReviewConnection.id,
          'room-ops',
          _customImageUrl,
        );

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          botsReviewApp(
            owner,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          ),
        );
        await botsShown(tester, find.text('Ops Room'));

        // Open room from roster, then open settings from room app bar.
        await tester.tap(find.byKey(const Key('bots-roster-room-room-ops')));
        await botsShown(tester, find.byKey(const Key('room-settings-button')));
        await botsStep(tester);
        await tester.tap(find.byKey(const Key('room-settings-button')));
        await botsShown(tester, find.byKey(const Key('room-settings-disband')));
        await botsStep(tester);

        // Tap Disband -> confirmation dialog appears; Cancel does nothing.
        final disbandBtn = find.byKey(const Key('room-settings-disband'));
        await tester.ensureVisible(disbandBtn);
        await tester.tap(disbandBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('room-disband-dialog')), findsOneWidget);
        expect(find.textContaining('permanent'), findsWidgets);
        await tester.tap(find.byKey(const Key('room-disband-cancel')));
        await tester.pumpAndSettle();
        expect(api.named('groups.disband'), isEmpty);

        // Confirm Disband -> calls groups.disband, drops image, pops room screen!
        await tester.tap(disbandBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('room-disband-confirm')));
        await botsStep(tester, 8);

        expect(api.named('groups.disband').length, 1);
        expect(find.byType(RoomSettingsScreen), findsNothing);
        expect(find.byType(BotRoomScreen), findsNothing);
        expect(
          RoomImageStore.readBytes(prefs, botsReviewConnection.id, 'room-ops'),
          isNull,
        );
      },
    );

    testWidgets('hides controls whose capability is absent', (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = BotsReviewGateway()
        ..roomMethods = [
          'groups.list',
          'groups.state',
          'groups.log',
          'groups.send',
          // Omit rename, context, members.update, disband.
        ];
      final owner = botsReviewOwner(api);
      addTearDown(owner.close);

      await tester.pumpWidget(_settingsHarness(owner, _opsRoom()));
      await botsShown(
        tester,
        find.byKey(const Key('room-settings-image-section')),
      );

      expect(find.byKey(const Key('room-settings-name-section')), findsNothing);
      expect(
        find.byKey(const Key('room-settings-context-section')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('room-settings-members-section')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('room-settings-disband-section')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('room-settings-no-server-caps')),
        findsOneWidget,
      );
    });

    testWidgets(
      'opens settings from roster room overflow menu without opening room first',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          botsReviewApp(
            owner,
            theme: nextGenTheme(Brightness.light, NextGenLook.instance),
          ),
        );
        await botsShown(
          tester,
          find.byKey(const Key('bots-room-menu-room-ops')),
        );
        await tester.tap(find.byKey(const Key('bots-room-menu-room-ops')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('bots-room-settings-room-ops')));
        await botsShown(tester, find.byType(RoomSettingsScreen));
        expect(find.byType(RoomSettingsScreen), findsOneWidget);
      },
    );

    testWidgets(
      'renders at 320 px width, 2.0 text scale, and Arabic RTL without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final errors = <FlutterErrorDetails>[];
        final prev = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prev);

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(
          _settingsHarness(
            owner,
            _opsRoom(),
            locale: const Locale('ar'),
            textScale: 2.0,
          ),
        );
        await botsShown(
          tester,
          find.byKey(const Key('room-settings-image-section')),
        );
        // Scroll through the entire settings page at 320 px / 2.0 scale / RTL.
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pump();
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pump();

        expect(errors, isEmpty);
      },
    );

    testWidgets(
      'BotRoomScreen displays RoomMedallion in header with custom image',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final prefs = await SharedPreferences.getInstance();
        await RoomImageStore.save(
          prefs,
          botsReviewConnection.id,
          'room-ops',
          _customImageUrl,
        );

        final api = BotsReviewGateway();
        final owner = botsReviewOwner(api);
        addTearDown(owner.close);

        await tester.pumpWidget(_roomHarness(owner, _opsRoom()));
        await botsShown(tester, find.byKey(const Key('room-header-medallion')));
        await botsShown(
          tester,
          find.byKey(const Key('room-medallion-custom-image')),
        );
        expect(
          find.byKey(const Key('room-medallion-custom-image')),
          findsOneWidget,
        );
      },
    );
  });
}
