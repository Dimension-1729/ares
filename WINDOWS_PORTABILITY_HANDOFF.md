# Windows Portability Fix Pass Handoff (5.3.4 → next integrated 6050 build)

- **Worktree:** `/Volumes/Storage/Hermes/workspace/ares-534-windows-repair`
- **Branch:** `fix/534-windows-portability`
- **Base commit:** `2e066e51191550da85ca6092ee913330f1f12a8c`
- **Frozen Windows RED source analyzed:** `/Volumes/Storage/Hermes/workspace/ares-dist/windows-5.3.4/{parent-windows-failure-summary.json,parent-gate-tests-main.jsonl,parent-gate-tests-main.err}` (`8353P / 19S / 67F`, `complete=true`, `runner_success=false`).
- **Scope discipline:** Zero skips added, zero platform gates weakened, zero perf budgets widened, zero production test flags, zero `pubspec.yaml`/`pubspec.lock`/`VERSION`/metadata/What's New/native/Core/dist-tooling edits.

> **Verification boundary:** All targeted verification below ran on macOS (`-j1`). **macOS passing does NOT prove Windows native file-lock (`ERROR 32`), `CreateFileMapping`, Windows 1 MB thread-stack, or S4U scheduled-task behavior.** Parent retains the frozen `2e066e51` Windows RED evidence and must re-run actual Windows host gates on the final integrated commit (bumped to `6050` / splits `60501`–`60503` / full `60504` / Play `60509` / Apple `6050`).

---

## 1. Root-Cause Summary & Fix Attribution (All 67 Failures)

| Category | Failing Tests (`2e066e51`) | Fixed by Host Env Only? | Fixed Here (Source / Test) | Files Changed |
| --- | ---: | --- | --- | --- |
| **A. Genuine Production Defects (Windows)** | **11** *(+1 compound in ownership)* | No (0) | **Source** (4 `lib/` files) | `attachment_video_file_ownership.dart`, `prepared_image_store.dart`, `delivered_files.dart`, `desktop_gateway_client.dart` |
| **B. Missing `TMPDIR` in Host Runner** | **34** | **Yes (34)** *(but `attachment_audio_service_test` #1 would then hit Cat A + `/` assertion)* | **Test** (`Directory.systemTemp` + path normalization) + `HOST_ENV_REQUIREMENTS.md` | `attachment_audio_service_test.dart`, `tailnet_initial_setup_test.dart`, `tailnet_onboarding_test.dart` |
| **C. `dart.bat` / Unix-only CLI Tools** | **4** *(1 also hit Cat A)* | **Partial (2)** (`dart.exe` fixes 2; `ssh-keygen`/`pgrep` need test fix) | **Test** (portable `dart.exe`, `ssh-keygen.exe`, `tasklist` resolvers) + `HOST_ENV_REQUIREMENTS.md` | `attachment_video_file_ownership_test.dart`, `fleet_update_admission_test.dart`, `workspace_terminal_page_test.dart` |
| **D. Test Path Separator / Git Worktree Formatting** | **10** | No (0) | **Test** (8 test/support files) | `attachment_video_preview_test.dart`, `attachment_video_service_test.dart`, `bots_profile_l10n_test.dart`, `certificate_file_picker_test.dart`, `client_certificate_traditional_pem_test.dart`, `gateway_clarify_images_test.dart`, `test/support/disposable_git_gateway.dart` |
| **E. Test FakeAsync / Real I/O / Windows Handle Races** | **8** | No (0) | **Test** (5 test files) | `desktop_clipboard_paste_test.dart`, `prepared_image_composers_test.dart`, `isolated_preview_test.dart`, `cross_machine_rooms_and_relay_test.dart`, `discover_catalogue_test.dart` |
| **Total** | **67** | **36** *(34 TMPDIR + 2 `dart.exe`, with 2 then unmasked onto Cat A)* | **67 / 67 addressed** | 4 `lib/` + 18 `test/` + 2 docs |

---

## 2. Genuine Production Defects Fixed in `lib/` (Causally Demonstrated)

1. **`lib/core/services/attachment_video_file_ownership.dart` (Primary prod defect — 5 failures directly + 2 unmasked)**
   - **Cause:** `_delete()` (line 95), `sweep()` (line 77), and `create()`'s error cleanup (line 36) called `directory.delete(recursive: true)` while `.owner-v1` was still open and exclusively locked. On Windows this fails with `PathAccessException ... errno = 32` (`ERROR_SHARING_VIOLATION`), breaking video/audio temp cleanup in production and failing 4 tests in `attachment_video_service_test.dart`, tearDown in `attachment_video_file_ownership_test.dart`, and tearDown in `video_playback_memory_test.dart` (and `attachment_audio_service_test.dart` once `TMPDIR` is fixed).
   - **Fix (Marker-Last Cross-Platform Cleanup):**
     - Preserved all ownership invariants: exclusive non-blocking `FileLock.exclusive` on `.owner-v1`, strong `_liveMarkers` set, same-PID skip before opening markers (protecting POSIX `fcntl` process-wide locks), fail-closed validation of directory names / non-symlink markers / exact `hermes-video-v1:<pid>\n` content, and idempotent `close()` (`_closing ??= _delete()`).
     - While holding the exclusive lock, `_deleteOwnedPayload()` deletes **only** owned non-marker entries via `_deleteEntryNoFollow()` without ever following symlinks. If payload deletion fails (e.g., an active reader still holds a file open on Windows), `_marker` stays open, locked, and retained in `_liveMarkers` until process death (fail-closed).
     - Only after payload deletion succeeds (and native disposal was already confirmed prior to `close()`) does `_releaseMarker()` close `_marker` and remove it from `_liveMarkers`, followed by non-recursive `_removeMarkerAndEmptyDirectory()` (which tolerates `PathNotFoundException` from a concurrent reaper and retries boundedly on transient Windows sharing violation during a racing `sweep()`).
     - Added an adverse-ordering multi-process test in `test/attachment_video_file_ownership_test.dart` exercising nested payload + foreign symlink preservation, `owner.close()` racing against an external `sweep` process, and multiple concurrent `sweep` processes racing on a dead child owner.

2. **`lib/core/services/prepared_image_store.dart` (Genuine Windows prod defect — 2 failures)**
   - **Cause:** `capture()` created `Directory('${root.path}/$id')` (mixed `/` on Windows) and stored `published.path` in `_preparing`, while `list()` enumerated `root.list()` returning Windows `\` paths. `_available(dir)` checked `!_preparing.contains(dir.path)` and `!_spent.contains(dir.path)`, which never matched on Windows — exposing in-progress uploads as immediately recoverable drafts.
   - **Fix:** Normalized all set/equality path keys via `_pathKey(String path) => File(path).absolute.uri.toFilePath()` in `_preparing`, `_spent`, `_available`, `prepare`, and `retire`.

3. **`lib/core/utils/delivered_files.dart` (Genuine Windows prod defect — 1 failure)**
   - **Cause:** `_boundConsecutiveQuoteDepth()` only collapsed contiguous `>>>` (`0x3e`), not CommonMark spaced quotes `> > > `. On Windows' default 1 MB thread stack, `'> ' * 10000` overflowed the stack inside `md.Document.parse()`, hit `on StackOverflowError { return const []; }`, and silently dropped all delivered file links in the message.
   - **Fix:** Extended `_boundConsecutiveQuoteDepth()` to collapse consecutive `>` markers separated by 0–3 spaces (CommonMark blockquote rule, still ignoring tabs and indented code) down to `retainedDepth = 64`, preserving CRLF, body spacing, and lazy quote exclusion.

4. **`lib/core/services/desktop_gateway_client.dart` (Genuine reconnect race — 3 failures)**
   - **Cause:** Inside `_openSocket()`, `onConnectionChanged(true)` triggered `unawaited(_rebindStoredSessions(client))` *inside* `client.connect()`, **before** `await client.waitForGatewayReady(...)` completed and **before** `_ws = client;` (line 580). On Windows loopback scheduling, `_rebindStoredSessions` ran while `_ws` was still `null` (causing `_checkSocket(client)` inside `_resumeOrCreateSingle` to throw `StateError`, silently swallowed) or still pointed to the prior dropped socket (causing early return), so `session.resume` was never sent after reconnect/wake.
   - **Fix:** Moved `unawaited(_rebindStoredSessions(client))` to immediately after `_ws = client;` (post-`waitForGatewayReady` and post-`_checkNotPaused`), guaranteeing `_ws` owns `client` and gateway session-authority framing is settled before re-binding.

---

## 3. Full 67-Failure File Matrix

| # | Test File | Win Fail Count | Root Cause | Category | Fix Applied |
| ---: | --- | ---: | --- | --- | --- |
| 1 | `test/attachment_audio_service_test.dart` | 2 | `Platform.environment['TMPDIR']!` null on Win; also `endsWith('/attachment.wav')` & `AttachmentVideoDirectoryOwner` lock on close | B + A + D | `Directory.systemTemp`, `uri.pathSegments.last`, prod ownership fix |
| 2 | `test/attachment_video_file_ownership_test.dart` | 2 | `Process.start/run('dart')` fails on `dart.bat` (`runInShell: false`); test 2 tearDown also hit `AttachmentVideoDirectoryOwner._delete` ERROR 32 | C + A | Portable `_dartExecutable()` resolver + prod marker-last fix + new concurrent-sweep/symlink test |
| 3 | `test/attachment_video_preview_test.dart` | 1 | `File('/private/...').absolute.path` vs `Uri.toFilePath()` slash normalization | D | Compare normalized `absolute.uri.toFilePath()` |
| 4 | `test/attachment_video_service_test.dart` | 5 | 4× `AttachmentVideoDirectoryOwner._delete` ERROR 32; 1× line 382 slash normalization | A (4) + D (1) | Prod marker-last fix + normalized `absolute.uri.toFilePath()` |
| 5 | `test/bots_profile_l10n_test.dart` | 1 | `f.path.split('/').last` returned full backslash path on Win | D | `f.uri.pathSegments.where((s) => s.isNotEmpty).last` |
| 6 | `test/certificate_file_picker_test.dart` | 1 | `File('${support.path}/oversized.pem')` vs `listSync()` `\` path mismatch in exclusion predicate | D | `Platform.pathSeparator` + normalized URI path comparison |
| 7 | `test/client_certificate_traditional_pem_test.dart` | 2 | Manual test dir used `/` (`support.path/client-certs/original`), causing `ClientCertificateService.deleteUnreferenced()` to miss match vs `\` and delete the seeded cert before reload | D | Use `Platform.pathSeparator` when seeding directory and PEM files |
| 8 | `test/cross_machine_rooms_and_relay_test.dart` | 1 | `_FakeLoopbackGateway._serve` called `ws.add(...)` after peer closed socket (`Bad state: StreamSink is closed`) | E | Guard `ws.readyState == WebSocket.open` before `ws.add` |
| 9 | `test/delivered_quote_depth_regression_test.dart` | 1 | `'> ' * 10000` bypassed `_boundConsecutiveQuoteDepth`, causing `StackOverflowError` on Windows 1 MB stack -> `[]` | A | Prod `_boundConsecutiveQuoteDepth` handles 0–3 spaces between `>` markers |
| 10 | `test/desktop_clipboard_paste_test.dart` | 3 | `Platform.isWindows` mock handler & `Pasteboard.image` ran async `dart:io` file ops inside `FakeAsync` -> 10-min timeout ×3 variants | E | Sync temp file setup in mock handler + `tester.runAsync(readClipboardAttachment)` |
| 11 | `test/desktop_power_test.dart` | 2 | Classic `DesktopGatewayClient` reconnect raced `_rebindStoredSessions` before `_ws = client` | A | Prod `_rebindStoredSessions` invoked after `_ws = client` |
| 12 | `test/discover_catalogue_test.dart` | 1 | Repeated `tester.pumpAndSettle()` in `FakeAsync` starved loopback `_SyntheticGatewayServer`, tripping 15s catalog timeout | E | `_settleWithIo(tester)` drains real loopback I/O alongside frame pumps |
| 13 | `test/fleet_update_admission_test.dart` | 1 | Hardcoded `/usr/bin/ssh-keygen` | C | Portable `_sshKeygenExecutable()` (System32 OpenSSH / Git `usr\bin` / `PATH`) |
| 14 | `test/gateway_clarify_images_test.dart` | 1 | `Directory('${tempRoot.path}/cache')` mixed `/` and `\` so `f.path != composerCached.path` picked `composer-draft.png` as `clarifyCached` | D | `Platform.pathSeparator` + normalized comparison + `imageCache` cleanup in `tearDown` |
| 15 | `test/git_review_blockers_test.dart` | 1 | `DisposableGitGateway._worktreeAdd` returned `root.path/.worktrees/...` (`\`) while `git worktree list --porcelain` returns `/` -> `WorkspaceFailure.mismatch` | D | Return canonical path reported by `_worktrees()` in `disposable_git_gateway.dart` |
| 16 | `test/git_review_operations_test.dart` | 2 | Same `_worktreeAdd` path separator mismatch (plus `_createPr` rejected Windows drive-letter `origin`) | D | Canonical `_worktrees()` path + Windows drive-letter regex in `_createPr` |
| 17 | `test/isolated_preview_test.dart` | 1 | Unhandled async `StateError('revoked')` fired during `await r.response.close()` before `expectLater` attached | E | Attach `final expected = expectLater(result, throwsStateError);` before `r.response.close()` |
| 18 | `test/prepared_image_composers_test.dart` | 2 | `tearDown` `root.delete(recursive: true)` hit ERROR 32 while `Image.file` (`ImmutableBuffer.fromFilePath`) handles were still live/un-drained | E | Evict `PaintingBinding.instance.imageCache` (`clear()` + `clearLiveImages()`) and drain `t.runAsync` before `root.delete` |
| 19 | `test/prepared_image_recovery_test.dart` | 2 | `PreparedImageStore._preparing` stored `/` while `root.list()` returned `\`, so in-progress capture appeared immediately recoverable | A | Prod `_pathKey` URI normalization in `prepared_image_store.dart` |
| 20 | `test/tailnet_initial_setup_test.dart` | 18 | `Platform.environment['TMPDIR']!` null on Windows | B | `Directory.systemTemp` |
| 21 | `test/tailnet_onboarding_test.dart` | 14 | `Platform.environment['TMPDIR']!` null on Windows | B | `Directory.systemTemp` |
| 22 | `test/video_playback_memory_test.dart` | 1 | `temporary.deleteSync(recursive: true)` hit ERROR 32 because `AttachmentVideoDirectoryOwner._delete()` failed on open `.owner-v1` | A | Prod marker-last fix in `attachment_video_file_ownership.dart` |
| 23 | `test/workspace_terminal_page_test.dart` | 1 | Hardcoded Unix `pgrep -x ares-pty` | C | Windows `tasklist /FI "IMAGENAME eq ares-pty.exe" /FO CSV /NH` parser |
| 24 | `test/ws_keepalive_test.dart` | 1 | `DesktopGatewayClient` reconnect raced `_rebindStoredSessions` before `_ws = client` | A | Prod `_rebindStoredSessions` invoked after `_ws = client` |
| | **Total** | **67** | | | **67 / 67 addressed** |

---

## 4. Verification Run on macOS (Bounded `-j1`)

1. **Memory check:** `memory_pressure -Q` = **58%** before `pub get`, **54%** before targeted `flutter test` (>= 30% threshold satisfied).
2. **Offline locked restore:** `flutter pub get --offline --enforce-lockfile` -> exit `0`; `git diff --stat pubspec.yaml pubspec.lock` = empty (0-byte lockfile diff).
3. **Formatter (edited Dart files only):** `git diff --name-only -- '*.dart' | xargs dart format` -> formatted 22 edited files.
4. **Fatal static analysis:** `flutter analyze --no-pub --fatal-infos` -> `No issues found! (ran in 19.8s)`, exit `0`.
5. **Targeted 24-file Flutter test run (`-j1`, JSON reporter, programmatically counted):**
   - Log: `scratch/targeted-mac-j1.jsonl` (`.err` = `0` bytes)
   - Result: **`257 passed / 0 skipped / 0 failed`**, `done.success = true` (duration `187.9s`, exit `0`).
   - Breakdown:
     - `attachment_audio_service_test.dart`: 7P/0S/0F
     - `attachment_video_file_ownership_test.dart`: 4P/0S/0F *(+1 new adverse-ordering/concurrent-sweep/symlink test; raises main suite total)*
     - `attachment_video_preview_test.dart`: 20P/0S/0F
     - `attachment_video_service_test.dart`: 22P/0S/0F
     - `bots_profile_l10n_test.dart`: 4P/0S/0F
     - `certificate_file_picker_test.dart`: 16P/0S/0F
     - `client_certificate_traditional_pem_test.dart`: 3P/0S/0F
     - `cross_machine_rooms_and_relay_test.dart`: 21P/0S/0F
     - `delivered_quote_depth_regression_test.dart`: 8P/0S/0F
     - `desktop_clipboard_paste_test.dart`: 30P/0S/0F
     - `desktop_power_test.dart`: 14P/0S/0F
     - `discover_catalogue_test.dart`: 6P/0S/0F
     - `fleet_update_admission_test.dart`: 9P/0S/0F
     - `gateway_clarify_images_test.dart`: 9P/0S/0F
     - `git_review_blockers_test.dart`: 17P/0S/0F
     - `git_review_operations_test.dart`: 2P/0S/0F
     - `isolated_preview_test.dart`: 5P/0S/0F
     - `prepared_image_composers_test.dart`: 3P/0S/0F
     - `prepared_image_recovery_test.dart`: 12P/0S/0F
     - `tailnet_initial_setup_test.dart`: 18P/0S/0F
     - `tailnet_onboarding_test.dart`: 14P/0S/0F
     - `video_playback_memory_test.dart`: 4P/0S/0F
     - `workspace_terminal_page_test.dart`: 6P/0S/0F
     - `ws_keepalive_test.dart`: 3P/0S/0F

---

## 5. Remaining Actions Held for Parent (Actual Windows Verification & Release Bump)

1. **Apply task-scoped host env updates** per `HOST_ENV_REQUIREMENTS.md` (prepend `C:\dev\flutter\bin\cache\dart-sdk\bin` ahead of `C:\dev\flutter\bin`; set task-owned `TMPDIR`/`TEMP`/`TMP` under `<root>\tmp-<token>`; verify `dart.exe` and `ssh-keygen.exe` pre-stage).
2. **Review & integrate this commit**, then bump build number to **`6050`** (splits `60501`/`60502`/`60503`, full `60504`, Play `60509`, Apple `6050`) — do not reuse `6049` / `60494` artifacts because this commit includes genuine production fixes in `lib/`.
3. **Re-run actual Windows host gates** (all 7 gates including `--min-total 8375 --require-suite certificate_file_ownership_test.dart`) on the integrated commit to confirm `0` failures on real Windows native locks, Windows stack size, `FileImage` handle teardown, and Windows loopback scheduling.
4. **Watchlist items for actual Windows run:**
   - Confirm `prepared_image_composers_test.dart` (`nextgen-restore` / `nextgen-edited`) releases `ImmutableBuffer.fromFilePath` handles cleanly after `imageCache.clear()` + `clearLiveImages()` + `50ms` real-IO drain on Windows.
   - Confirm `discover_catalogue_test.dart` completes Step 8 without tripping `DiscoverController`'s 15s catalog timeout under `-j2` load on Windows.
   - Confirm `git_review_operations_test.dart` passes past `gitWorktreeRemove` through `gitCreatePullRequest()` on Windows now that both `_worktreeAdd` and `_createPr` are fixed.
