# Handoff: `h1/room-migration-completion`

Branch: `h1/room-migration-completion` (cut from `6f67fa9f`; local commits only, not pushed/tagged).

## Status per item

### 1. Account-namespaced migration provenance & uncertain-create persistence — **DONE**
- **`RoomMigrationStore`, `RoomMigrationRecord`, `MigrationPeerIdentity`, `RoomMigrationStatus` (`lib/core/services/cross_machine_rooms.dart`)**:
  - Persists migration provenance via `SharedPreferences` under `ares.room_migration.v1.<ownerKey>` and creation intents under `ares.room_migration_intent.v1.<ownerKey>`, with serialized read/modify/write queue (`_serialized`) and bounded retention (`maxRecordsPerOwner = 64`, `maxIntentsPerOwner = 32`).
  - `ownerKeyFor` computes a one-way SHA-256 digest binding `(connection.id, normalizedProfile, normalizedHomeOrigin, signInMethod, dashboardUsername, HermesSignInVault principal, credentialDigest)`. No raw secrets, peer RoomLink grants, tokens, passwords, or custom headers are persisted; `RoomMigrationRecord.parse` explicitly rejects records containing `grant`, `deployment_token`, `dashboard_password`, or `api_key`.
  - Records store home connection/profile/origin, original room ID/name, original `authority_gateway_id`, `authority_epoch`, `revision`, canonical member signatures (`canonicalRoomMemberSignatures`), replacement room ID/name, deliberately removed member ID/label, required retained peer identities (`MigrationPeerIdentity`), `cancel_id`, and `RoomMigrationStatus` (`active` or `disbandUncertain`).
  - `CrossMachineRoomCoordinator.startAgainWithoutPeer` persists exact creation intent (`room_id`, `name`, `members`) before `groups.create`, retains it across uncertain failures/restarts, clears it on confirmed create or `RoomRefusal`, and saves/clears `RoomMigrationRecord` depending on whether `originalDisbanded` succeeded.

### 2. Authoritative readiness, source-drift fencing, idempotent completion & explicit abandonment — **DONE**
- **`evaluateReplacementReadiness` & `evaluateOriginalRoomState` (`lib/core/services/cross_machine_rooms.dart`)**:
  - Replacement readiness is derived strictly from fresh `groups.state` (`RoomReadResult`), requiring `!replacementState.room.disbanded`, all `requiredPeers` present in `replacementState.room.members` with exact `(memberId, installationId, profile, capabilityDigest)`, `driverStatus != null` when peer members exist/are required, and `peer_routes` status `'ready'` for every retained and replacement peer member (never stale local flags).
  - `reconcileMigrationOnLoad` fresh-reads `groups.state(originalRoomId, include_disbanded: true)` on replacement room load; if `status == disbandUncertain` and the source room is already disbanded on the server, confirms completion idempotently and clears the persisted record.
  - `completeRoomMigration` requires valid `WorkspaceTarget` + owner key match, re-reads replacement readiness AND original `groups.state(originalRoomId, include_disbanded: true)` immediately before `groups.disband`:
    - Aborts safely without disbanding on owner switch (`abortedOwnerChanged`), replacement disbanded (`abortedReplacementDisbanded`), missing/unready replacement peer (`abortedReplacementNotReady`), external original disband (`abortedOriginalAlreadyDisbanded`), or original drift (`abortedOriginalDrifted`: `authorityChanged`, `epochChanged`, `revisionChanged`, `membershipChanged`). Never refreshes drifted provenance to force-end a changed source.
    - Persists `disbandUncertain` before sending `groups.disband` with `record.cancelId`. On transport error / lost reply, reconciles idempotently via `groups.state(originalRoomId, include_disbanded: true)` when target remains current, or preserves `disbandUncertain` for retry on reconnect/reopen.
    - Clears persisted record ONLY on confirmed disband (`RoomTombstone` matching `originalRoomId` or `disbandUncertain` + `disbanded == true`) or explicit user abandonment (`abandonRoomMigration`).

### 3. Shared Classic/NextGen replacement-room UI & localization — **DONE**
- **`RoomMigrationStatusCard`, `OutgoingRoomMigrationBanner`, `showFinishMigrationConfirmationDialog`, `showAbandonMigrationConfirmationDialog` (`lib/core/screens/cross_machine_room_widgets.dart`)**:
  - Embedded in `BotRoomScreen` (`lib/core/screens/bots_screen.dart`), which is shared by Classic (`BotsScreen.openBotRoom`) and NextGen (`MainPage._openRoom` -> `openBotRoom`).
  - Offers `"Finish migration"` (`Key('room-migration-finish-button')`) ONLY when authoritative reads prove replacement readiness, `groups.disband` is supported, and original source is intact (or `disbandUncertain` retrying after transient probe error).
  - Confirmation dialog (`Key('room-migration-finish-confirm-dialog')`) names BOTH original and replacement rooms and explains the original room will be stopped, peer access revoked, and permanently disbanded.
  - Exposes original room status + `"Open original room"` link, retryable failure messages (`Key('room-migration-error')`), `"Check original room"` (`Key('room-migration-recheck-button')`), and confirmed `"Dismiss migration"` abandonment (`Key('room-migration-abandon-button')`), plus `didUpdateWidget` / `_onAccountChanged` isolation.
  - Rejoining peers in `BotRoomScreen._rejoinPeer` continues to enforce explicit per-peer saved-gateway selection, `SavedConnection.isSnapshotCurrent` epoch checks, and fresh grant confirmation without automatically disbanding the original room.
- **Localization (`ng_h1mg_room_migration_*`)**:
  - Appended 37 new `ng_h1mg_` keys to all 14 ARB files (`lib/l10n/app_{en,ar,de,es,fr,ja,ko,pt,pt_BR,ru,uk,zh,zh_Hans,zh_Hant}.arb`) and regenerated `lib/l10n/app_localizations*.dart` via `flutter gen-l10n`.

### 4. Contract limits & documented TOCTOU race (no upstream/RPC edits)
- Verified pinned Hermes Agent contracts:
  - `hermes-agent/gateway/session_group_controls.py:47,72-73` and `hermes-agent/tui_gateway/contracts/groups_bot_relay.py:374-391` define `groups.disband` parameters strictly as `{'room_id', 'cancel_id', 'profile'}` (closed schema; extra parameters are rejected with `invalid_params`).
  - `groups.disband` does NOT accept a client `expected_revision` or `expected_epoch` parameter (`groups.members.update` is the group control using `expected_revision`), and there is no cross-gateway atomicity between home and peer gateways.
  - **Documented race**: A narrow TOCTOU window exists between the client's fresh `groups.state(originalRoomId, include_disbanded: true)` check (verifying authority gateway, epoch, revision, membership, and non-disbanded state) and the server executing `groups.disband`. Mitigation: immediate pre-disband read, `cancel_id` idempotency, `disbandUncertain` provenance persistence before RPC dispatch, and idempotent post-drop source read reconciliation.

### 5. Partial / Blockers
- **Simulated local gateways only**: Verification ran against local loopback `_StrictLoopbackGateway` (validated by `strictAuthorityRefusal`) and `BotsReviewGateway` / `MemorySignInSecretStore` / mock `SharedPreferences`, not against three live external Hermes Agent gateways or real accounts/messages.
- **Combined native/full suite**: Deferred to parent per lane instructions.

## Verification commands & exact observed results
- `flutter gen-l10n` — **PASS** (exit 0; pre-existing ICU plural warnings only on unrelated `app_ru.arb`/`app_uk.arb` keys).
- `flutter analyze --no-pub --fatal-infos` — **PASS** (`No issues found! (ran in 2.1s)`).
- Focused migration, cross-machine, room, bot, l10n, canonical wire & connection suites:
  - `flutter test --no-pub -j2 test/room_migration_completion_test.dart test/cross_machine_rooms_and_relay_test.dart test/group_chat_actions_test.dart test/room_settings_and_create_test.dart test/bots_screen_test.dart test/bots_review_regression_test.dart test/bots_roster_search_test.dart test/bots_sections_test.dart test/nextgen_sidebar_agents_test.dart test/room_medallion_and_store_test.dart test/release_admin_l10n_test.dart test/events_handshake_review_fix_test.dart test/theme_source_guard_test.dart test/canonical_wire_pending_lanes_capture_test.dart test/bots_room_member_target_test.dart test/canonical_wire_services_capture_test.dart test/canonical_wire_nextgen_capture_test.dart test/canonical_wire_classic_capture_test.dart test/connection_manager_test.dart test/connection_list_transactions_test.dart test/saved_connection_transaction_order_test.dart` — **PASS** (391 passed, 0 failed).
  - Covers (in `test/room_migration_completion_test.dart`): three loopback gateways (`strictAuthorityRefusal`), multi-peer `startAgainWithoutPeer` -> explicit per-peer rejoin -> explicit completion, reopen record under same owner, account/connection/profile/username/token/`HermesSignInVault` isolation, authority/epoch/revision/membership drift & external disband abort, replacement missing/offline peer abort, stale saved selection during Rejoin rejecting before peer dial, lost `groups.create` across restart (zero duplicate rooms), lost `groups.disband` (both committed-on-server idempotent reconciliation and uncommitted retry with same `cancel_id`), refusal retry + abandonment confirmation, owner switch during confirmation dialog, 320px/2x UI layout with zero overflow, and zero persisted secrets in `SharedPreferences`.
  - Preserved `test/cross_machine_rooms_and_relay_test.dart` unmodified (all 21 existing cross-machine & uncertain-create tests pass).

## Modified & added files
- Modified:
  - `lib/core/services/cross_machine_rooms.dart`
  - `lib/core/screens/cross_machine_room_widgets.dart`
  - `lib/core/screens/bots_screen.dart`
  - `lib/l10n/app_{en,ar,de,es,fr,ja,ko,pt,pt_BR,ru,uk,zh,zh_Hans,zh_Hant}.arb` and generated `lib/l10n/app_localizations*.dart`
- Added:
  - `test/room_migration_completion_test.dart`
  - `HANDOFF-room-migration-completion.md`
