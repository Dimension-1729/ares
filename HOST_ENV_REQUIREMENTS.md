# Windows Host Runner Environment Requirements

This document specifies the task-scoped environment prerequisites for running the Ares Windows verification gates (`host-gates.ps1`) on the Windows build/test host **without modifying global OS `PATH`, global Python, or machine-wide environment variables**.

> **Scope note:** Existing `ares-dist/windows-5.3.4/` scripts and frozen failure logs were intentionally left untouched. Parent owns regenerating pinned tooling for the next integrated commit (build `6050` family).

---

## 1. Required Task-Scoped `PATH` Additions

Prepend the following directory **before** `C:\dev\flutter\bin` inside the scheduled-task process environment (`$env:PATH`):

| Requirement | Exact Host Path | Why Required |
| --- | --- | --- |
| Native Dart VM executable (`dart.exe`) | `C:\dev\flutter\bin\cache\dart-sdk\bin` (specifically `C:\dev\flutter\bin\cache\dart-sdk\bin\dart.exe`) | `C:\dev\flutter\bin` exposes `dart.bat`, not `dart.exe`. `dart:io` `Process.start('dart', ...)` / `Process.run('dart', ...)` with default `runInShell: false` cannot execute `.bat` wrappers and fails with `ProcessException: The system cannot find the file specified` (`process_win.cc:577`). Prepending `C:\dev\flutter\bin\cache\dart-sdk\bin` ensures any bare `'dart'` invocation resolves to `dart.exe`. *(Test helper `test/attachment_video_file_ownership_test.dart` now also resolves `dart.exe` portably via `Platform.resolvedExecutable` / `FLUTTER_ROOT`, so both host-level and test-level defenses are in place.)* |

### Existing Tooling to Retain & Verify (No Global `PATH` Edits)

- **System32 bsdtar (pinned first, before any Git `usr\bin`):** `C:\Windows\System32\tar.exe` (verified working).
- **OpenSSL / Git tools:** `C:\dev\git\cmd` (`git.exe`) and `C:\dev\git\usr\bin` (`openssl.exe`, `ssh-keygen.exe`).
- **Windows OpenSSH:** `C:\Windows\System32\OpenSSH\ssh-keygen.exe` (or `C:\dev\git\usr\bin\ssh-keygen.exe` as fallback; `test/fleet_update_admission_test.dart` checks System32 OpenSSH, `C:\dev\git\usr\bin`, and `PATH` in order).
- **Flutter / CMake / FFmpeg / Python / NuGet:** `C:\dev\flutter\bin`, `C:\dev\cmake\bin`, `<root>\ffmpeg-lgpl` (`ARES_TEST_FFMPEG`, `ARES_TEST_FFPROBE`), `<root>\tools`, and private Python from `gate-env.json`.
- **Windows `tasklist.exe`:** `C:\Windows\System32\tasklist.exe` (standard OS binary, used by `test/workspace_terminal_page_test.dart` on Windows instead of Unix `pgrep`).

---

## 2. Required Task-Owned Temporary Directory Environment

Set **all three** temporary-directory variables to a clean, task-owned directory under the release root (e.g., `$taskTmp = "$root\tmp-$token"`):

```powershell
$taskTmp = "$root\tmp-$token"
New-Item -ItemType Directory -Force -Path $taskTmp | Out-Null
$env:TMPDIR = $taskTmp
$env:TEMP   = $taskTmp
$env:TMP    = $taskTmp
```

### Why Required

1. Windows S4U scheduled tasks populate `TEMP`/`TMP` (`C:\Users\hermes\AppData\Local\Temp`) but do **not** define Unix `TMPDIR`.
2. In the frozen `2e066e51` Windows run, **34 of 67** failures were `Null check operator used on a null value` from `Platform.environment['TMPDIR']!` (`test/attachment_audio_service_test.dart` ×2, `test/tailnet_initial_setup_test.dart` ×18, `test/tailnet_onboarding_test.dart` ×14).
3. Those 34 tests have been fixed to use `Directory.systemTemp` (which respects `TEMP`/`TMP` on Windows and `TMPDIR` on POSIX), **and** setting task-owned `TMPDIR`/`TEMP`/`TMP` isolates all test scratch files inside `<root>\tmp-<token>` (preventing cross-run contamination in `C:\Users\hermes\AppData\Local\Temp`, ensuring deterministic cleanup, and guarding against any future fixture that reads `TMPDIR`).

---

## 3. Pre-Stage Verification Checklist (Parent Must Verify on Actual Windows Host)

Before staging the next pinned build (`6050`), verify the following in the actual S4U scheduled task context:

1. **Dart native executable exists and runs directly (no shell wrapper):**
   - `Test-Path -LiteralPath 'C:\dev\flutter\bin\cache\dart-sdk\bin\dart.exe'` is `True`.
   - `& 'C:\dev\flutter\bin\cache\dart-sdk\bin\dart.exe' --version` exits `0`.
   - `(Get-Command dart.exe).Source` resolves to `C:\dev\flutter\bin\cache\dart-sdk\bin\dart.exe` (ahead of `C:\dev\flutter\bin\dart.bat`).
2. **Task-root temp directory is writable and clean:**
   - `$taskTmp` exists, is empty at gate start, and `$env:TMPDIR`, `$env:TEMP`, `$env:TMP` all equal `$taskTmp`.
   - Verify non-ASCII/long-path headroom: keep `$root` short (e.g., `C:\a534` / `C:\a534-6050`).
3. **Symlink creation remains permitted in the S4U task context:**
   - Confirmed working in the `2e066e51` run (`unknown, missing, corrupt and symlink ownership fail closed` passed on Windows).
4. **OpenSSH `ssh-keygen.exe` is present:**
   - At least one of `C:\Windows\System32\OpenSSH\ssh-keygen.exe` or `C:\dev\git\usr\bin\ssh-keygen.exe` exists and runs with exit code `0`.
5. **System32 `tar.exe` remains pinned ahead of Git `usr\bin`:**
   - `$env:SystemRoot\System32\tar.exe --version` reports `bsdtar` (exit `0`).
6. **No global OS mutations:**
   - Machine/user `PATH`, global Python, and `PUB_CACHE` (`C:\dev\pub-cache`) remain untouched.
