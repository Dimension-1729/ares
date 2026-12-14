# Handoff: `h1/cross-machine-rooms`

Branch: `h1/cross-machine-rooms` (cut from `4b37ef80`; local commits only, not pushed).

## Status per item & action

### 1. Cross-machine Group Rooms (`groups.peer.*`) — **DONE**
- **Isolated peer lifecycle & credentials**:
  - `DesktopPeerGatewaySession` (`lib/core/services/cross_machine_rooms.dart`) opens short-lived, isolated `DesktopGatewayClient.fromConnection(peerConnection)` instances fenced by `ConnectionMutationBarrier`, dialing ONLY the explicitly selected peer connection with ONLY that peer's own origin, credentials, deployment token, and custom headers. Never switches or replaces the active chat gateway socket.
  - `filterEligiblePeerConnections` / `loadEligiblePeerConnections` exclude the active home connection, connections without dashboard auth, and any connection sharing the home's normalized gateway base URL.
- **Peer discovery & strict capability/security validation**:
  - `CrossMachineRoomCoordinator.discoverPeerConnection` runs ONLY when the user explicitly taps "Discover peer bots" (`CreateRoomPeerPickerSection` in `lib/core/screens/cross_machine_room_widgets.dart`). Never auto-dials saved connections on screen open.
  - `evaluatePeerTarget` enforces `groups.peer.invite`, `room_link.enabled == true`, `protocol_versions` containing `2`, `link_modes` containing `'direct'`, `persistent_process == true`, `text == true && attachments == false`, matching `target_profile`, `approval_mode != 'off'` (never bypasses approvals), `validateRoomLinkUrl` (HTTPS required off-loopback; plaintext HTTP restricted to loopback; rejects credentials/query/fragment), matching `installation_id == authority_gateway_id`, and valid 64-char hex `catalog_digest`.
  - Surfaces exact localized operator guidance (`peerSetupGuidanceText`) matching Desktop's `PEER_SETUP_TEXT` for blocked profiles.
- **Cross-machine room creation, grant minting/registration & revoke on disband**:
  - `CreateRoomSheet` (`lib/core/screens/room_settings_screen.dart`) supports mixed local + peer rosters (2–6 members, or >= 2 peer bots) with deterministic disambiguated peer handles (`buildCrossMachineRoster`), `CrossMachineRoomCreationIntent` preserving `room_id` across uncertain retries, and mandatory explicit confirmation (`showPeerGrantConfirmationDialog`) naming home + peer targets/endpoints before calling `groups.peer.invite` -> `groups.peer.register`.
  - `CrossMachineRoomCoordinator.seatPeerMember` re-reads home `groups.state(include_disbanded: true)` before minting any peer grant (fencing disbanded rooms or moved `(authority_gateway_id, authority_epoch)`), verifies exact invitation catalog/endpoint/install identity, and revokes the grant via `groups.peer.revoke` with exact `targetProfile` scope if the room disbanded during registration.
  - Partial join failures leave the room created and surface `unjoined` peers in an inline banner + `RoomPeerJoinSection` so individual peers can be retried.
  - `RoomPeerInvitation.toString()` redacts the bearer `grant` token.
- **Peer route status, Rejoin, Start Again Without Peer, and Settings locking**:
  - `RoomDriverStatus.peerRoutes` (`PeerRouteStatus`), `RoomSummary.authorityEpoch`, `RoomMember` peer getters (`isPeer`, `peerInstallationId`, `peerCapabilityDigest`, `peerProfile`), and `RoomLogEvent.actorConnectionId` parsed in `lib/core/services/remote_bots.dart`.
  - `BotRoomScreen` (`lib/core/screens/bots_screen.dart`) renders peer route status badges (`connected`, `not joined`, `reauthorization required`, `offline`), `authority.lost` / `authority.claimed` events, `RoomPeerJoinSection` with explicit gateway-selection + grant-confirmation Rejoin flow, and confirmed destructive "Start again without peer" (`CrossMachineRoomCoordinator.startAgainWithoutPeer`) which disbands the original room ONLY when all remaining peers seat and navigates to the replacement room.
  - `RoomSettingsScreen` (`lib/core/screens/room_settings_screen.dart`) uses `roomMemberSelectionKey` so peer seats sharing a profile name with local bots never collide or drop, locks peer seats from `groups.members.update`, and preserves `expected_revision` / conflict reload.

### 2. Cross-machine replication & authority promote/demote (`groups.replicate`, `groups.replica_state`, `groups.promote`, `groups.demote`) — **INTENTIONALLY OMITTED (not exposed on canonical gateway / Desktop)**
- **Source evidence**:
  - `hermes-agent/gateway/session_group_controls.py:16-37`: `GROUP_METHODS` on the canonical gateway explicitly omits `groups.replicate`, `groups.replica_state`, `groups.promote`, and `groups.demote`.
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/canonical-groups-contract.test.ts:53-63`: Desktop's own contract test asserts `groups.promote` is an undeclared canonical group method (`Undeclared canonical group method: groups.promote`).
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/`: Desktop exposes zero UI or user actions for `groups.replicate`, `groups.replica_state`, `groups.promote`, or `groups.demote` (only standalone `tui_gateway/methods_groups.py` defines them for internal replica plumbing).
  - Per brief ("cross-machine room state/replication/authority promote/demote only where Desktop exposes meaningful user actions; verify no feature invented unsupported parameters"), no unsupported UI or speculative RPC calls were added.

### 3. Cross-gateway Bot DM relay & teammate delivery waits (`bot_relay.*`, `bot_delivery.list`) — **DONE**
- **Teammate delivery waits (`bot_delivery.list`)**:
  - `LiveTeammateWaitsBanner` and `TeammateWaitsStrip` (`lib/core/screens/bot_relay_widgets.dart`) embedded in canonical `BotChatPage` (`lib/core/screens/bots_screen.dart`) and `CrossGatewayBotRelaySheet`.
  - Read-only strip rendering `queued`, `claimed`, `working`, `waiting_on_you` (`approval`/`clarify`), and `failed` (including `unknown_outcome` with explicit "never resent automatically" rule), persisting dismissed failed IDs via `BotDeliveryDismissStore` (`SharedPreferences`), pausing when backgrounded/covered, and hiding silently on `-32601` unsupported gateways.
- **Cross-gateway DM send, peer roster sync, and bounded outbox relay (`bot_relay.*`)**:
  - Accessible from Bots roster & detail sheet via "Cross-gateway & deliveries" (`CrossGatewayBotRelaySheet`).
  - Explicit peer gateway selection -> explicit "Discover peer bots" -> explicit confirmation dialog before `bot_relay.deliver` (`sendCrossGatewayDm`, routed through `CanonicalWire._botDelivery` on canonical sockets so `author` and qualified `(@handle@connection)` stamps match `CanonicalBotDeliverParams`).
  - Explicit confirmation dialog before `bot_relay.roster.sync` (`syncPeerRosters`, pushing only each gateway's peers to the other).
  - Bounded outbox relay (`drainAndRelayOutbox` using `bot_relay.outbox.drain` + `bot_relay.deliver` + `bot_relay.reply`, plus live `bot_relay.outbox.pending` indicator): serializes per `(target_connection, target_profile)` lane, never re-delivers ACKed or `unknown_outcome` (`ambiguous` / post-send transport error) envelopes, and bounds pre-dispatch peer-offline retries (`maxOfflineRetries = 3`) before settling with `runtime_offline`.

## Hermes Agent v1.0.0 contract citations
- Wire & canonical contracts:
  - `hermes-agent/tui_gateway/contracts/groups_bot_relay.py:101-744`
  - `hermes-agent/tui_gateway/contracts/canonical.py:708-748`
  - `hermes-agent/gateway/session_group_controls.py:16-62`
  - `hermes-agent/gateway/session_group_peers.py:23-202`
  - `hermes-agent/gateway/hosted_room_peer.py:371-395`
  - `hermes-agent/gateway/hosted_room_discussion.py:260-333`
  - `hermes-agent/tui_gateway/methods_bot_relay.py:31-170`
  - `hermes-agent/bots/relay.py:330-440`
  - `hermes-agent/bots/failure_reasons.py:16-161`
- Desktop reference implementations:
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/canonical-group-peers.ts`
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/canonical-group-peer-join.tsx`
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/canonical-groups-contract.test.ts:53-63`
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/relay.ts:450-908`
  - `hermes-agent/apps/desktop/src/plugins/hermes-bots/teammate-waits.tsx`

## Verification commands & exact results
- Locale generation:
  - `flutter gen-l10n` — **PASS** (exit 0; all 14 locales generated with 79 `ng_h1xm_` keys; pre-existing ICU plural warnings only on unrelated `app_ru.arb`/`app_uk.arb` keys).
- Static analysis:
  - `flutter analyze --no-pub --fatal-infos` — **PASS** (`No issues found! (ran in 4.0s)`).
- New cross-machine & relay test suite:
  - `flutter test --no-pub test/cross_machine_rooms_and_relay_test.dart` — **PASS** (13 passed, 0 failed).
  - Covers: RoomLink URL/capability security checks, two independent loopback `NextGenGateway`/`DesktopGatewayClient` endpoints validated against `strictAuthorityRefusal` (origin/token/custom-header isolation, active chat socket untouched, unselected 3rd peer untouched, disband-during-register `groups.peer.revoke`, stale epoch fence, creation intent `room_id` reuse, `bot_relay.deliver` canonical author translation, `bot_relay.roster.sync`, `bot_relay.outbox.drain`/`reply` duplicate-prevention & `unknown_outcome` non-resend, bounded `maxOfflineRetries = 3` peer-offline retry, `startAgainWithoutPeer` disband-only-on-full-seat, same-gateway refusal), plus 320px / 2x text-scale widget tests (`CreateRoomSheet`, `BotRoomScreen` peer rejoin + incomplete approval lock + start-without-peer replacement navigation, `CrossGatewayBotRelaySheet`, `RoomSettingsScreen` colliding-profile peer lock & revision conflict, `LiveTeammateWaitsBanner` `-32601` graceful hide).
- Focused regression suites:
  - `flutter test --no-pub -j2 test/cross_machine_rooms_and_relay_test.dart test/group_chat_actions_test.dart test/room_settings_and_create_test.dart test/bots_screen_test.dart test/bots_review_regression_test.dart test/bots_roster_search_test.dart test/bots_sections_test.dart test/nextgen_sidebar_agents_test.dart test/room_medallion_and_store_test.dart test/release_admin_l10n_test.dart test/events_handshake_review_fix_test.dart test/theme_source_guard_test.dart test/canonical_wire_pending_lanes_capture_test.dart` — **PASS** (179 passed, 0 failed).
  - `flutter test --no-pub -j2 test/bots_room_member_target_test.dart test/canonical_wire_services_capture_test.dart test/canonical_wire_nextgen_capture_test.dart test/canonical_wire_classic_capture_test.dart` — **PASS** (49 passed, 0 failed).
- Combined full suite: deferred to parent per continuation instructions.

## Limitations & honest verification scope
- **Simulated local gateways only**: All dual-gateway wire, security, and UI tests run against local loopback `_FakeLoopbackGateway` (enforcing `strictAuthorityRefusal`) and in-memory `BotsReviewGateway` test fixtures — NOT against two live remote Hermes Agent gateways or external accounts.
- **No background daemon relay loop**: Unlike Desktop's renderer-wide background `setInterval` relay (`relay.ts`), Ares performs peer discovery, cross-gateway DM sends, roster sync, and outbox drain explicitly on user action in `CreateRoomSheet`, `BotRoomScreen`, and `CrossGatewayBotRelaySheet` (keeping mobile battery/socket lifecycle bounded and avoiding unsolicited background dials).
- **Start again without peer with multiple remaining peers**: `BotRoomScreen._confirmAndStartWithoutPeer` passes `peerConnectionsByInstallation: const {}` so it never silently dials or mints grants on other peer gateways without explicit confirmation; any remaining peer members in the replacement room appear in `RoomPeerJoinSection` for explicit per-peer Rejoin.

## Modified & added files
- Modified:
  - `lib/core/services/remote_bots.dart`
  - `lib/core/screens/bots_screen.dart`
  - `lib/core/screens/room_settings_screen.dart`
  - `lib/l10n/app_{en,ar,de,es,fr,ja,ko,pt,pt_BR,ru,uk,zh,zh_Hans,zh_Hant}.arb` and generated `lib/l10n/app_localizations*.dart`
- Added:
  - `lib/core/services/cross_machine_rooms.dart`
  - `lib/core/screens/cross_machine_room_widgets.dart`
  - `lib/core/screens/bot_relay_widgets.dart`
  - `test/cross_machine_rooms_and_relay_test.dart`
  - `HANDOFF-cross-machine-rooms.md`
