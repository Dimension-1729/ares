# Ordinary-chat inline bot turns

> This document describes the original **local-only/text-only** mode. The native shared history, supported-upload and cross-device-link mode is implemented separately; see [shared inline bot turns](shared-inline-bot-turns.md) for its consent/setup flow, authoritative correlation, bounds and verified hand-off.

A normal `@bot` send is explicit client orchestration, not `message_agent`.
The selected chat receives its own prompt unchanged in public presentation and
keeps its selected model. Canonical Bot Chat pages explicitly retain their
existing model-owned `message_agent` workflow rather than changing their DM
semantics. In ordinary chats the model-facing suffix says Ares owns the tagged bot
submissions and forbids duplicate tool-based contact.

## Supported gateway contract

For each distinct, exact local roster profile (excluding the source profile):

1. Persist a local intent under the source connection/configuration recovery
   fingerprint, profile and stored session ID.
2. Wait for the original chat's `prompt.submit` acceptance. Revalidate the roster.
3. Open an isolated profile-bound `NextGenGateway` using the existing saved
   connection. Create a fresh session with the supported `session.create` fields
   `source`, unique `title`, `hidden: true`, and `follow_profile_config: true`.
   No main-chat model/provider override is copied into it.
4. Persist its returned stored session ID and stable submission UUID before
   invoking the existing `prompt.submit` path. The physical child submit and
   compatibility fallback are guarded by the source ownership lease.
5. Render that child's real `NgChatController` assistant blocks, tool/reasoning
   expansion, notices, approval/question panels, profile face and activity in
   the original transcript. Never subscribe to the bot's canonical Bot Chat.

The gateway sources audited read-only were `gateway/session_controls.py`
(`submission`, `_create`) and `gateway/session_policy.py`. Ordinary chats cannot
use `message_agent`: `tools/message_agent_tool.py` restricts that tool to managed
canonical Bot Chats. No routing fields were added to `prompt.submit`.

## Ownership and recovery

- Repeated tags resolve once; unknown, ambiguous, foreign, escaped, qualified,
  email and code references cannot dispatch.
- The per-source ledger freezes child IDs. Repeating the original submission
  never repeats a submitted/uncertain child. A failed main admission can be
  explicitly retried; still-planned children only run after main acceptance
  and fresh roster validation.
- Reopen reads the ledger, revalidates the local roster, and resumes exact child
  sessions/history. It never creates or submits work automatically.
- A lost create/admission outcome remains unconfirmed. There is deliberately
  no automatic retry or inference from equal prose.
- Runtime rebinding revokes new pending dispatch leases without destroying
  already-admitted exact child sessions. Observation/request authority is separate
  from the pending paid-submit lease, so a physically submitted child can still
  surface a question after that lease is revoked. Stored-source replacement, account
  mutation and controller destruction still revoke the whole coordinator.
  Disposal interrupts known
  running children best-effort and closes their gateways; cancellation cannot
  be guaranteed if the host is unreachable.
- The parent gateway's existing background-retention decision includes owned
  child work even after the main model finishes. Reusing a retained parent
  intentionally keeps its child controllers. Approvals are never auto-answered.
- Cross-bot replay ordering/deduplication is delegated to each real controller's
  own canonical event cursor. Bot groups have stable request-time placement;
  their contents are not interleaved token-by-token with other authors.

## Deliberate first-version limits

- Each tag starts an independent **text-only** turn. Earlier main-chat history
  and attachments are not copied; this is labelled in all supported locales and
  stated in the bot's model-facing context.
- The bot uses its profile configuration but not its canonical chat's history.
- Correlation is device-local, not added to the source server transcript. It
  is hidden in source historical windows and below a known loaded-page boundary;
  return to latest/load the corresponding page to see those groups. It
  does not sync to another device or become input to the selected model, and
  source-chat exports currently remain the main transcript.
- Unknown creates/submissions are held rather than automatically repaired.
  A new explicit user send is new billable work.
- No live paid inference was used for verification. Tests use real loopback
  HTTP/WebSocket clients and the pinned strict gateway contract validator.

## Regression evidence

At frozen base `adb7047734f7db527bc0d983b7d0a1c6795f78fd`, running
`flutter test --no-pub test/inline_bot_wire_view_regression_test.dart --reporter expanded`
with the same pre-fix-public-API regression file produced two behavioral failures:
no `Bot result from its own model` widget, both live and after reopen. The initial
wire regression also failed because only one submit existed instead of three.

Focused coverage lives in:

- `test/agent_mention_dispatch_test.dart`: supported physical frames, distinct
  profile sessions, unchanged source model/session, repeated tags and exact retry.
- `test/inline_bot_chat_test.dart`: multiple authors, real live rendering,
  quiet/verbose status, approval and clarify responses on their own profile,
  durable reopen without submits, out-of-order replay, deduplication, account /
  profile / source fences, uncertain outcomes, and retention after main finish.
- `test/inline_bot_wire_view_regression_test.dart`: live and reopened normal view,
  intentionally executable unchanged against the pre-fix public API.

The real approval/clarify widget cycle also exposed an existing animation restart
bug: medallion/halo states disposed and recreated animation controllers under a
single-ticker provider. Their provider mixins now allow those repeated live
working/waiting/idle transitions.

## Verification commands

All commands ran from the isolated worktree with
`env -u PYTHONPATH TMPDIR=/Users/sam.russell/.hermes/cache/scratch`:

- `flutter pub get` — exit 0, no dependency changes.
- `flutter gen-l10n` — exit 0 (existing Russian/Ukrainian ICU warnings).
- `dart run tool/check_l10n_placeholders.dart` — exit 0; all 13 translated
  catalogues have complete source-ordered keys and matching placeholders/ICU.
- `flutter analyze --fatal-infos` — exit 0, no issues.
- `git diff --check` — exit 0.

Initial implementation checkpoint (exit 0, **58 tests passed**):

```sh
flutter test --no-pub \
  test/agent_mention_dispatch_test.dart \
  test/inline_bot_chat_test.dart \
  test/inline_bot_wire_view_regression_test.dart \
  test/agent_activity_test.dart \
  test/pantheon_test.dart \
  test/composer_bot_mentions_test.dart \
  test/nextgen_tool_row_privacy_test.dart \
  test/gateway_clarify_images_test.dart \
  test/server_profile_nextgen_turn_preservation_regression_test.dart \
  --reporter expanded
```

`ARES_INLINE_BOT_SCREENSHOT=<output.png>` additionally captures the live
multi-author view and waiting card in `inline_bot_chat_test.dart`. The generated
capture was inspected; test-font glyph boxes mean native typography remains a
manual build/device gate, not something this fixture proves.

Maintainability self-check: 8/10. The isolated coordinator and view part avoid
expanding the already-large chat classes; persisted phase strings and long
recovery/dispatch methods remain candidates for a later typed-state cleanup.
