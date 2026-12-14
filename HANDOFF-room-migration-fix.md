# Handoff: `h1/room-migration-fix`

Branch: `h1/room-migration-fix` (cut from `22fb35b5`; local commit only, not pushed/tagged).

## Summary of Fixes (All 4 Review Findings)

### 1. HIGH — Immutable Source Provenance Before First Create (`startAgainWithoutPeer`)
- **Changed**: `RoomMigrationStore.beginCreationAttempt` and `CrossMachineRoomCoordinator.startAgainWithoutPeer` in `lib/core/services/cross_machine_rooms.dart`.
- Before the first `groups.create` RPC, the exact creation payload (`room_id`, `name`, `members`) AND the immutable source snapshot (`original_authority_gateway_id`, `original_authority_epoch`, `original_revision`, `original_member_signatures`, `required_peers`, `removed_member_id`, `removed_member_label`, `cancel_id`) are persisted together.
- On retry after a lost `groups.create` reply, `startAgainWithoutPeer` reads the persisted provenance alongside the creation payload and **never** reconstructs or rebases provenance from the retry's freshly loaded `room` or `remaining` list.
- If `room` passed to `startAgainWithoutPeer` drifted from the first snapshot, `startAgainWithoutPeer` blocks automatic disband even when `unjoined.isEmpty`, and later `completeRoomMigration` detects drift via fresh `groups.state(include_disbanded: true)` and returns `MigrationCompletionStatus.abortedOriginalDrifted` without calling `groups.disband`.

### 2. MEDIUM — Replacement-Indexed Pre-Create Recovery & Single-Value Atomic Transitions
- **Changed**: `RoomMigrationStatus.createUncertain`, `RoomMigrationStore` unified `v2` owner envelope, `CrossMachineRoomCoordinator.startAgainWithoutPeer`, and `reconcileMigrationOnLoad` in `lib/core/services/cross_machine_rooms.dart`, plus `BotRoomScreen._load` in `lib/core/screens/bots_screen.dart`.
- **Single serialized acknowledged value**: `ares.room_migration.v1.<ownerKey>` stores `{ "v": 2, "records": { ... }, "intents": { ... } }` within one `SharedPreferences` value (with backward-compatible read of legacy v1 flat maps and `ares.room_migration_intent.v1.<ownerKey>`).
- **Zero handoff gap**:
  - Pre-create write persists BOTH `intents[attemptKey]` AND `records[replacementRoomId]` (`status: RoomMigrationStatus.createUncertain`, indexed by `replacementRoomId`) in a single acknowledged `setString` before `groups.create`.
  - Direct reopen of `replacementRoomId` after a dropped `groups.create` reply discovers the `createUncertain` record via `loadMigrationForReplacementRoom`, and `reconcileMigrationOnLoad` promotes `createUncertain` -> `active` once `groups.state` proves the replacement room exists on the server.
  - On `groups.create` return, `saveActiveAttempt` persists `status: RoomMigrationStatus.active` before `homeTarget.checkCurrent()` or peer seating while retaining `attemptKey` until `startAgainWithoutPeer` finishes peer seating/handoff (so target invalidation or peer-seating failure preserves both replacement-indexed recovery and exact-ID retry).
  - On `RoomRefusal`, `clearCreationAttempt` removes both the intent and `createUncertain` record in one serialized write.

### 3. MEDIUM — Owner Namespace Binding for Custom Headers, Vault Access Headers & mTLS Identity
- **Changed**: `RoomMigrationStore.ownerKeyFor` and `_resolveClientCertificateIdentity` in `lib/core/services/cross_machine_rooms.dart`.
- Canonicalizes effective custom headers (`normalizeRemoteHeaders(connection.customHeaders)` merged with origin-scoped `HermesSignInVault.instance.accessHeadersFor(originUri)` with Access headers taking transport precedence), normalizes header names to lowercase, sorts by header name, and hashes them inside `credDigest`.
- Resolves mTLS identity when `connection.clientCertificate != null` by reading certificate chain and private key PEM bytes, validating leaf X.509 structure via `X509CertificateDer`, verifying loadability with `TlsClientFactory(includeAndroidUserCas: false).securityContextFor(cert)` (with single retry for OpenSSL error-queue clearing), and hashing leaf/chain DER SHA-256 + cert/key PEM SHA-256 + `privateKeyPassword` inside `credDigest`. Changes in certificate file contents at the same path or between unencrypted certificates produce distinct namespaces.
- Fails closed with `RoomMigrationCredentialIdentityException` (clear non-secret error, no fallback namespace) if connection identity, origin, or mTLS certificate/key credentials cannot be resolved.
- Includes `gatewayPrefix`, `singleLogin`, `signInMethod`, `dashboardUsername`, `dashboardProxied`, normalized `profile`, `origin`, and vault `sessionFor` principal. Never logs or persists raw secrets, custom headers, or PEM/key material.

### 4. MEDIUM — Fail-Closed Storage Boundary Semantics
- **Changed**: `RoomMigrationStore` (`_readKey`, `_writeKey`, `_readOwnerState`, `_writeOwnerState`), `CrossMachineRoomCoordinator`, and `BotRoomScreen` + `ng_h1mg_room_migration_storage_failed` / `ng_h1mg_room_migration_identity_unavailable` in all 14 ARBs.
- **Storage boundary semantics**:
  - `SharedPreferences.getInstance()` returning `null` or throwing, `prefs.getString` throwing, corrupt/non-Map stored JSON, and `prefs.setString` / `prefs.remove` returning `false` or throwing all raise `RoomMigrationStorageException`.
  - Because `SharedPreferences` mutates its in-memory `_preferenceCache` before platform acknowledgement, failed/unacknowledged writes mark the key dirty in an `Expando<_MigrationPrefsOwner>` and call `prefs.reload()` to restore the confirmed on-disk state; subsequent reads check the dirty fence and reload before reading.
  - Pre-create write failure blocks `groups.create` even when an explicit `intent` parameter is passed; pre-disband write failure (`completeRoomMigration` -> `MigrationCompletionStatus.abortedPersistenceFailed`, and `startAgainWithoutPeer` when `unjoined.isEmpty`) blocks `groups.disband` and preserves the `active` record unchanged.
  - Read failures (`loadMigrationForReplacementRoom`, `loadMigrationForOriginalRoom`, `beginCreationAttempt`) and cleanup failures (`remove`, `clearCreationAttempt`, `abandonRoomMigration`) are never swallowed when they affect recovery.

## Remaining Upstream Contract Limit (Unchanged)
- Verified pinned Hermes Agent contract (`hermes-agent/gateway/session_group_controls.py:47,72-73`, `hermes-agent/tui_gateway/contracts/groups_bot_relay.py:374-391`): `groups.disband` accepts strictly `{room_id, cancel_id, profile}` with no `expected_revision` or `expected_epoch` parameter and no cross-gateway atomicity. No wire parameters were invented; the narrow TOCTOU window between the fresh pre-disband `groups.state(include_disbanded: true)` fence and `groups.disband` execution remains documented and mitigated by `cancel_id` idempotency and pre-disband `disbandUncertain` persistence.

## RED / GREEN Verification Evidence

### RED on Base `22fb35b5` (Exact Final Regression Bytes in `test/room_migration_completion_test.dart`)
- Command (with `lib/` checked out at `22fb35b5` and final `test/room_migration_completion_test.dart`):
  `flutter test --no-pub test/room_migration_completion_test.dart`
- Result: **EXIT 1** — `7 passed, 5 failed` (zero compile incompatibilities; all 5 failures are genuine bug reproductions):
  - `Finding 1 (HIGH)`: `Expected: <3>, Actual: <4>` (rebased lost-create provenance to rev 4).
  - `Finding 2 (MEDIUM)`: `Expected: not null, Actual: <null>` (direct replacement reopen after dropped create returned `null`).
  - `Finding 3 (MEDIUM)`: `Expected: not 'a795bf7e8d889acd2af894847cbef3882a56a082b89df2171199cc9a2c7fdc3d'` (same-ID custom header change produced identical owner key).
  - `Finding 4 (MEDIUM)`: `Expected: throws <Instance of 'Exception'>, Actual: emitted <Instance of 'StartRoomWithoutPeerResult'>` (swallowed `false` pre-create write ack).
  - `Finding 4 (MEDIUM) UI`: `Expected: <0>, Actual: <1>` (`BotRoomScreen` dispatched `groups.disband` despite `false` `SharedPreferences` write ack).

### GREEN After Fixes
- `flutter gen-l10n` — **PASS** (exit 0; pre-existing ICU plural warnings only on unrelated `app_ru.arb`/`app_uk.arb` keys).
- `flutter analyze --no-pub --fatal-infos` — **PASS** (`No issues found! (ran in 3.0s)`).
- `flutter test --no-pub -j2 test/room_migration_completion_test.dart test/cross_machine_rooms_and_relay_test.dart test/group_chat_actions_test.dart test/room_settings_and_create_test.dart test/bots_screen_test.dart test/bots_review_regression_test.dart test/bots_roster_search_test.dart test/bots_sections_test.dart test/nextgen_sidebar_agents_test.dart test/room_medallion_and_store_test.dart test/release_admin_l10n_test.dart test/events_handshake_review_fix_test.dart test/theme_source_guard_test.dart test/canonical_wire_pending_lanes_capture_test.dart test/bots_room_member_target_test.dart test/canonical_wire_services_capture_test.dart test/canonical_wire_nextgen_capture_test.dart test/canonical_wire_classic_capture_test.dart test/connection_manager_test.dart test/connection_list_transactions_test.dart test/saved_connection_transaction_order_test.dart` — **PASS** (`396 passed, 0 failed`).
- `flutter test --no-pub test/tls_client_factory_test.dart test/mtls_state_regression_test.dart` — **PASS** (`28 passed, 0 failed`).
