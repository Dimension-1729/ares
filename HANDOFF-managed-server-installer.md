# Managed server installer handoff — private 60444 source

> Parent combined-cut update: current client pins now use reviewed core `2527abef2e6afafd396fe144e8ee436dd21dbd39`, not the old fc installer baseline. The combined 748-test gate, actual SSH bootstrap and separately consented native activation/readback passed. The hold and baseline paths below are historical; final APK/publication receipts remain the authority for shipping status.

## Outcome

Implemented a typed opt-in direct-SSH installer and separate loopback activation, with verified host fingerprints, fixed release bytes/digests, frozen owner/host admission, durable UUID receipts, no blind retry and no automatic connection/migration/sharing. Entry points are Shared bot setup and Host operations. Every new string is in all 14 source-ordered ARBs with generated locales; translations are supplied, not English fallbacks. Recut is 5.3.1+6044 / full 60444 / splits 60441–60443; Windows remains 5.3.1.0. 6043/6042 historical fastlane notes and changelog sections remain intact.

Publication implementation is in the separately owned `/Volumes/Storage/Hermes/workspace/ares-server-distribution/server/shared-context` namespace. It uses the sanctioned repository/venv/python-deps/config stages, a full history-free Git source bundle with exact tree equality, locked PM inputs, bounded digest-verified downloads, fresh-home validation and actual authenticated native readbacks. No frozen core files or delivered 60434 worktree were changed. No dependency, signing, native payload or platform pin changed.

## IMPORTANT combined-core hold (new parent steering)

Parent is implementing the **new bot completion/results + coordinator continuation** request in a separate core lane. This installer writer did not investigate or change that lane. **The currently checked-in manifest/Dart pins and scratch candidate are installer-baseline evidence only, not the final combined server release. DO NOT publish them as the combined result.**

After parent supplies the reviewed merged core worktree/40-hex HEAD, from publication worktree:

```sh
/opt/homebrew/bin/python3 server/shared-context/package.py \
  --core "$MERGED_CORE_WORKTREE" --commit "$MERGED_CORE_SHA" \
  --output "$NEW_PRIVATE_SCRATCH_PACKAGE"
/opt/homebrew/bin/python3 server/shared-context/pin_client.py \
  --package "$NEW_PRIVATE_SCRATCH_PACKAGE" \
  --app /Volumes/Storage/Hermes/workspace/ares-managed-server-installer
```

The explicit `--commit` rejects refs/malformed hashes/HEAD mismatches; no core revision is hardcoded forever in the packager or deployed client installer. `pin_client.py` verifies bytes and updates both publication manifest and Dart pins deterministically. Re-run the real source/bootstrap/native proofs and combined group completion tests before publication/signing. Keep the one combined server version and one new 60444 APK; no extra release is requested.

## Verified baseline proof

- Candidate: `/Users/sam.russell/.hermes/cache/scratch/ares-server-v1-guarded`.
- Baseline frozen input fc0d6d3ec186afe6fa76885fc3017574fad8ee54; history-free snapshot 7b41c451107bdde3243aae488e904632eed0fa28, exact tree 2810dffd882427c7acb0b4bcbad88b817239af6c, one commit, no remotes.
- Runner SHA256 18a5080d83647c80e631150af26e3b15a862703ab9ba6549773702b167395b6d.
- Full source bundle SHA256 541a496c5a069ad767459cf14e5eb8fbb7db5f10fa677118ff2ce7c54ec0a4e0; size 123090596. Single-thread repacking reproduced the exact hash.
- `/Users/sam.russell/.hermes/cache/scratch/ares-server-v1-guarded-ssh`: actual task-owned loopback sshd, generated test keys and force-command fencing. Wrong host key refused; real sanctioned bootstrap, locked PM and authenticated runtime.describe/chat.bridge.describe passed.
- Separate activation proof passed on that candidate, refused a second start and terminated exactly its owned native process, with PID-marker cleanup confirmed.
- `/Users/sam.russell/.hermes/cache/scratch/ares-server-v1-release-proof/proof.json`: actual unsupported predecessor boot and native method-not-found, followed by a separate compatible full-source installation. All 32700 original files/symlinks stayed byte-identical. Source input/core tree matches candidate; runner subsequently gained bounded source size and clearer outer refusal reporting. Those newer bytes are independently covered by candidate SSH/start proof.
- Proofs substitute ONLY the unpublished fixed source asset with its exact local bundle. Real bootstrap subprocesses, dependencies, source and native APIs are not mocked. Public CDN availability cannot be claimed before parent publication/readback.

## Focused checks already run

- 54 Flutter tests passed: managed installer, release identity, What's New, shared bridge UI/l10n/service/edges.
- 10 Flutter tests passed: Host operations screen/localization and l10n placeholders. Existing log visibility remains intact; long installer explanation was moved below host diagnostics.
- Fatal-info analysis of all changed functional Dart and installer tests passed.
- 19 Python installer/packager tests passed, including real wrong-ref clone with valid digest, wrong digest, foreign/symlink/unsafe roots, busy/partial/duplicate activation, receipts, download failure, explicit reviewed-HEAD validation and Google OAuth redistribution refusals.
- All 14 ARBs source-order/placeholders check passed; only pre-existing Russian/Ukrainian ICU warnings remain.
- Real Linux aarch64 non-root bootstrap/native validation and separately consented loopback activation also passed, on the task-owned native Linux volume `ares-managed-installer-proof-v1-native`; duplicate start refused and owned PID cleanup confirmed. Initial minimal image lacked libatomic1 and a macOS case-insensitive bind mount broke Python terminfo symlinks; the corrected disposable proof host uses native Linux storage plus explicit runtime libraries, with no frozen-core/PM workaround.
- 11 release-material/README Python tests passed. A full fresh source repack using the new explicit `--commit` CLI reproduced byte-identical runner and manifest. Detailed commands, action IDs, Linux qualification and all parent gates are in publication `server/shared-context/VERIFICATION.md`.

## Deliberate v1 limits

Fresh install + separately consented **authenticated loopback start only**. Existing/partial managed versions and uncertain/busy state are refused; no in-place update/restart/rollback/delete occurs without a future native quiescence proof. Existing versions/data are preserved. No automatic LAN/VPN/public listener, service registration, provider/history migration or connection enrollment. A separately configured safe tunnel and provider/connection setup are required for phone use. Embedded Android is not replaceable remotely. An already admitted remote step may finish on its original account after client close; later client writes are fenced and the action cannot redirect/retry.

Google OAuth: baseline exact source has no Connect-with-Gemini/solstice/Google-account OAuth package or Nous registered-client default in runtime areas. Packaging audits that absence and fails closed on additions; original LICENSE/fork notices are retained. No own OAuth app, live tokens or user login state is provisioned/copied.

## Parent gates

Merged new core SHA -> deterministic repackage/repin -> combined full suite/native build/sign -> parent-only server publication under `ares-shared-context-v1.0.0` with `make_latest=false`, never a `v*` tag -> fetch/read back exact release metadata/assets/digests -> private 60444 delivery. No Android/store publication or live server install is authorized by this task. Current remote-write tool policy needs a fresh human approval turn for publication.
