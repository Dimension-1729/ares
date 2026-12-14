# Handoff: `h1/cross-machine-fix`

Branch: `h1/cross-machine-fix` (cut from `a66986d4`, leaving original feature `h1/cross-machine-rooms` unmerged; local commits only, not pushed/tagged).

## Review findings fixed

### 1. HIGH — Stale `SavedConnection` credential snapshots after completed edits/deletion
- **Snapshot epoch binding (`lib/core/models/connection.dart`, `lib/core/services/connection_manager.dart`)**:
  - `SavedConnection` now binds private `_snapshotEpoch = ConnectionMutationBarrier.capture(id)` at construction time, preserved across `copyWith` via private `SavedConnection._withEpoch`, and exposes `snapshotEpoch` and `isSnapshotCurrent` (`ConnectionMutationBarrier.isCurrent(id, _snapshotEpoch)`). Caller-created or copied snapshots cannot adopt a post-mutation epoch.
  - `ConnectionManager.saveSingleLoginConnection` and `ConnectionManager.saveLocalDeviceConnection` rebind the returned `SavedConnection` after `_commitCredentialAndMetadata` so newly saved objects reflect the post-commit epoch.
- **Service & session rejection before client construction/dial (`lib/core/services/cross_machine_rooms.dart`)**:
  - `DesktopPeerGatewaySession` binds `_epoch = connection.snapshotEpoch` (instead of capturing a new epoch at session open) and defers `DesktopGatewayClient.fromConnection(connection)` until `bindTarget()` after checking `ConnectionMutationBarrier.isCurrent(connection.id, _epoch)`.
  - `CrossMachineRoomCoordinator.discoverPeerConnection`, `seatPeerMember`, `createRoomWithPeers`, `startAgainWithoutPeer`, and `CrossGatewayBotRelayService.sendCrossGatewayDm`, `syncPeerRosters`, `drainAndRelayOutbox` all check `isSnapshotCurrent` BEFORE `_openPeerSession` and before home mutation RPCs (`groups.state`, `groups.create`, `bot_relay.outbox.drain`). Existing home fences remain unchanged.
- **UI invalidation, refresh & re-confirmation (`lib/core/screens/room_settings_screen.dart`, `lib/core/screens/cross_machine_room_widgets.dart`, `lib/core/screens/bot_relay_widgets.dart`, `lib/core/screens/bots_screen.dart`)**:
  - `CreateRoomSheet` and `CrossGatewayBotRelaySheet` listen to `ConnectionMutationBarrier`, clear stale peer selections/discovered bots, refresh `peerConnectionsLoader()`, and require fresh selection/discovery/confirmation (`ng_h1xm_peer_changed_refresh`).
  - `CreateRoomSheet._discoverPeerBots`, `CreateRoomSheet._submit` (before and after `showPeerGrantConfirmationDialog`), `BotRoomScreen._rejoinPeer` (after gateway picker and after `showPeerGrantConfirmationDialog`), and `CrossGatewayBotRelaySheet._discoverPeerBots` / `_confirmAndSendDm` / `_drainOutbox` reject stale peer selections before any client construction or dial.

### 2. HIGH — Draining for one selected peer permanently failed unselected peers' queued messages
- **Fix (`lib/core/services/cross_machine_rooms.dart`)**:
  - `CrossGatewayBotRelayService.drainAndRelayOutbox` and `_deliverClaimedEnvelope` now retain envelopes targeting unselected connections in `_pendingBySender[homeConnection.id]` without calling `bot_relay.reply`, without incrementing `_offlineAttempts`, and without marking `_ackedEnvelopeIds` or `_unknownOutcomeIds`.
  - When the user later selects the previously unselected peer connection, `drainAndRelayOutbox` processes and delivers that envelope's original `id` and ACKs `bot_relay.reply` once. Ambiguous/unknown-outcome suppression and bounded `maxOfflineRetries = 3` for true unreachable selected peers remain preserved.

### 3. MEDIUM — Pairwise roster sync replaced the gateway-wide roster and dropped other peers/clients
- **Contract verification**:
  - Pinned Hermes Agent contracts (`hermes-agent/tui_gateway/contracts/groups_bot_relay.py:624-625`, `hermes-agent/tui_gateway/methods_bot_relay.py:31-53`, `hermes-agent/gateway/session_bot.py:666-681`, `hermes-agent/bots/relay.py:137-145`) provide only `bot_relay.roster.sync`, which atomically overwrites the entire `roster.json` on the recipient gateway, with no read, list, or incremental merge/upsert RPC. A pairwise mobile sync cannot read or preserve rows pushed by other clients or other peers on either recipient.
- **Fail-closed fix (`lib/core/services/cross_machine_rooms.dart`, `lib/core/screens/bot_relay_widgets.dart`)**:
  - `CrossGatewayBotRelayService.syncPeerRosters` fails closed with `WorkspaceException(WorkspaceFailure.unsupported)` without opening a peer session or calling `bot_relay.roster.sync` on either gateway (and rejects stale peer snapshots first with `WorkspaceFailure.stale`).
  - `CrossGatewayBotRelaySheet` omits the destructive pairwise sync button (`bot-relay-sync-rosters`) and displays an accurate localized explanation (`ng_h1xm_relay_sync_unavailable` / `Key('bot-relay-sync-unavailable')`) while preserving `bot-relay-drain-outbox` and explicit DM send. No speculative RPC was added.

### 4. MEDIUM — `startAgainWithoutPeer` generated a new replacement on retry after an uncertain create
- **Fix (`lib/core/services/cross_machine_rooms.dart`)**:
  - Extended `CrossMachineRoomCreationIntent` with `CrossMachineRoomCreationPayload` (`roomId`, `name`, `members`) and `payloadFor(...)`.
  - `CrossMachineRoomCoordinator.startAgainWithoutPeer` retains the exact replacement `room_id`, `name`, and `members` payload keyed by `(homeConnection.id, homeProfile, originalRoomId, removedMemberId)` in `_startWithoutPeerIntents` across uncertain failures (dropped response / disconnect / screen reopen) until confirmed success or definitive `RoomRefusal`.
  - Original room is disbanded ONLY after confirmed replacement create and all remaining peer members seat (`unjoined.isEmpty`).

### 5. MEDIUM — Dismissing `CrossGatewayBotRelaySheet` during `_init` caused `setState` after dispose
- **Fix (`lib/core/screens/bot_relay_widgets.dart`)**:
  - Added `_disposed` tracking and `!mounted || _disposed` guards before and after every `await` in `_init`, `_refreshDeliveries`, `_bound`, `_refreshPeers`, `_discoverPeerBots`, `_confirmAndSendDm`, and `_drainOutbox`.
  - `_refreshDeliveries` guards `!mounted || _disposed` and home barrier validity before its initial `setState`, and `_bound` refuses to open or bind a pane after disposal (and closes any pane bound concurrently with disposal).

## Localization (`ng_h1xm_*`)
- Appended 2 unique keys to all 14 ARB files (`lib/l10n/app_{en,ar,de,es,fr,ja,ko,pt,pt_BR,ru,uk,zh,zh_Hans,zh_Hant}.arb`) and regenerated `lib/l10n/app_localizations*.dart` via `flutter gen-l10n`:
  - `ng_h1xm_peer_changed_refresh`
  - `ng_h1xm_relay_sync_unavailable`

## Verification commands & exact results

### RED verification on `a66986d4` (using final `test/cross_machine_rooms_and_relay_test.dart` bytes in a temporary detached worktree, removed afterwards)
- Command:
  `git worktree add --detach /tmp/ares-red-check a66986d4 && cp test/cross_machine_rooms_and_relay_test.dart /tmp/ares-red-check/test/cross_machine_rooms_and_relay_test.dart && (cd /tmp/ares-red-check && flutter pub get --offline >/dev/null && flutter test --no-pub test/cross_machine_rooms_and_relay_test.dart)`
- Result: **FAIL (exit 1; 11 passed, 10 failed)**:
  - `Finding 1 (HIGH)` loopback: `bindTarget()` emitted `WorkspaceTarget` instead of throwing `WorkspaceException(WorkspaceFailure.stale)`.
  - `Finding 1 (HIGH, UI)` `CrossGatewayBotRelaySheet`: `bot-relay-error` not shown (`0` widgets).
  - `Finding 1 (HIGH, UI)` `CreateRoomSheet`: stale `room-peer-chip-peer-cr-mut-workbot` still present (`1` widget).
  - `Finding 1 (HIGH, UI)` `BotRoomScreen` Rejoin: `peerOpens` was `1` instead of `0`.
  - `Finding 2 (HIGH)`: `bot_relay.reply` posted `'reason': 'runtime_offline'` for unselected `conn-c`.
  - `Finding 3 (MEDIUM)` loopback & UI: `syncPeerRosters` emitted `PeerRosterSyncResult` instead of `WorkspaceException(WorkspaceFailure.unsupported)`, and `bot-relay-sync-rosters` was still rendered.
  - `Finding 4 (MEDIUM)`: retry generated a new `room_id` (`room-8aca5d66-3b8` vs `room-1c69bc94-c62`).
  - `Finding 5 (MEDIUM)`: threw `setState() called after dispose(): _CrossGatewayBotRelaySheetState`.
- Cleanup: `git worktree remove --force /tmp/ares-red-check` — exit 0.

### GREEN verification on `h1/cross-machine-fix`
- Locale generation:
  - `flutter gen-l10n` — **PASS** (exit 0; pre-existing ICU plural warnings only on unrelated `app_ru.arb`/`app_uk.arb` keys).
- Static analysis:
  - `flutter analyze --no-pub --fatal-infos` — **PASS** (`No issues found! (ran in 2.9s)`).
- Cross-machine & relay regression suite:
  - `flutter test --no-pub test/cross_machine_rooms_and_relay_test.dart` — **PASS** (21 passed, 0 failed).
- Focused cross-machine, room, bot & canonical wire suites:
  - `flutter test --no-pub -j2 test/cross_machine_rooms_and_relay_test.dart test/group_chat_actions_test.dart test/room_settings_and_create_test.dart test/bots_screen_test.dart test/bots_review_regression_test.dart test/bots_roster_search_test.dart test/bots_sections_test.dart test/nextgen_sidebar_agents_test.dart test/room_medallion_and_store_test.dart test/release_admin_l10n_test.dart test/events_handshake_review_fix_test.dart test/theme_source_guard_test.dart test/canonical_wire_pending_lanes_capture_test.dart test/bots_room_member_target_test.dart test/canonical_wire_services_capture_test.dart test/canonical_wire_nextgen_capture_test.dart test/canonical_wire_classic_capture_test.dart` — **PASS** (236 passed, 0 failed).
- Connection manager & transaction suites:
  - `flutter test --no-pub -j2 test/connection_manager_test.dart test/connection_list_transactions_test.dart test/saved_connection_transaction_order_test.dart` — **PASS** (148 passed, 0 failed).
- Combined full suite: deferred to parent per brief.

## Unresolved limitations
- **Simulated local gateways only**: Verification ran against local loopback `_FakeLoopbackGateway` and in-memory `BotsReviewGateway` / `_MemoryCredStore` fixtures, not live remote gateways, accounts, or real messages.
- **Pairwise roster sync unavailable on mobile**: `bot_relay.roster.sync` is a global replacement RPC without a remote roster read/merge endpoint in Hermes Agent v1.0.0; mobile fails closed rather than overwriting rosters maintained by Desktop or other clients.
- **Multi-peer `startAgainWithoutPeer` migration**: `BotRoomScreen._confirmAndStartWithoutPeer` passes `peerConnectionsByInstallation: const {}` so remaining peers are not dialed/granted without explicit per-peer confirmation. The original room is intentionally preserved (not disbanded) when any remaining peer is unjoined; rejoining those remaining peers later inside the replacement room does **not** automatically resume migration or disband the original room.
