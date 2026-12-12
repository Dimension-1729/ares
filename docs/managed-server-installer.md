# Optional separate Ares-managed server

Private client recut: **5.3.1+6044** (full ARM64 **60444**, splits **60441/60442/60443**). This feature does not run when Ares is installed or updated. Open **Shared bot setup → Separate Ares-managed server**, or **Host operations → Separate Ares-managed server**.

## What changes

After explicit consent, Ares connects directly to the chosen SSH account using the independently verified SHA256 host fingerprint. Unknown/changed fingerprints are not accepted automatically. A fixed, digest-pinned Ares server release is installed in `~/.local/share/ares-server/versions/ares-shared-context-v1.0.0`, with its own source checkout, locked PM environment, private user home and Hermes data home. No arbitrary URL, source ref, shell command, target directory, root or sudo installation is exposed by the client.

**Nothing is migrated.** Existing Hermes roots, Git origins, provider/model/fallback settings, history, profiles, services and saved Ares connections remain untouched. Configure providers on the new server separately. A new managed session is not the original source chat; the installer never relinks a bot or copies an old session. Sharing remains off until its existing native consent flow is used.

## Support floor and limits

- POSIX Linux/macOS non-root account, Python 3.11+, Git, Bash, Curl, CA certificates and the native libraries required by the pinned Hermes PM runtime. No package-manager or privilege-elevation stage is run on the SSH host.
- The sanctioned installer performs only repository, venv, python-deps and config stages in the private prefix. No shell-profile, launcher, desktop, provider-setup or gateway-service stages run.
- Embedded Android runtimes, Docker/system conversions, public/reverse-proxy listeners and automatic LAN/Tailscale setup are unsupported. A disposable Linux container is a **test host**, not a deployment recommendation.
- V1 starts only on native authenticated **loopback**, using the core's private runtime-control authentication and purpose-bound session tickets. Remote use requires a separately configured secure tunnel and connection setup. The installer does not display, log, persist in a receipt or automatically import a runtime credential, and does not add a connection.
- Installation validates real authenticated `runtime.describe` and `chat.bridge.describe` in a disposable home. Because sharing is disabled, native `runtime.describe` intentionally does **not** advertise `chat-bridge-v1` yet. No model call or sharing enablement is needed or performed to prove method support.
- Starting the actual managed instance requires a second explicit consent. It earns readiness again through both native APIs, not through an install receipt or an exit code. It creates one no-model validation session in the **new** instance only.
- Existing managed versions, partial installs, unknown receipts/locks, changed configuration and previous/uncertain activation markers are refused. V1 does not update, restart, roll back or delete a previously used instance because it cannot yet establish a native quiescence/ownership proof for those operations. This keeps any previous version/data intact rather than guessing that it is idle.

## Uncertainty and cancellation

Every admitted action gets a fresh UUID and a durable local admission record before the remote command. The remote receipt is also durable. A lost reply is not permission to install or start again. **Read existing action receipt** queries the exact stored UUID on the same host/account/fingerprint. Editing the target cannot redirect that action. Closing the screen or switching the owning connection invalidates the client fence and closes its SSH channel. An already admitted remote step may finish on its original host; cancellation cannot undo those writes. It cannot automatically activate or resume into a new host/account. Unknown transactions require operator inspection; do not delete receipt/lock/version files to force a retry.

## Publication boundary

Server artifacts are separate from Android releases. The fixed URLs and exact hashes are generated from the publication worktree's `server/shared-context` tools. The server release uses the tag `ares-shared-context-v1.0.0` and **must not become the latest app release** (`make_latest=false`). No `v*` tag or Android/store publication is requested by this feature.

The parent must publish the exact verified server bytes and read them back before delivering a client that relies on their URLs. Until that happens, download failure is honest unavailability, not installed compatibility. See `server/shared-context/release-manifest.json` in the publication branch and its README for reproducible packaging and test evidence.

## Google OAuth redistribution policy

The frozen distribution retains the original LICENSE and its Third-Party Credentials and Fork Notice. It does not bundle a Connect-with-Gemini/Google-account OAuth provider or a Nous Google OAuth client default. Packaging fails closed if a registered Google client default or one of the relevant OAuth provider packages is introduced. Google API-key/Vertex providers do not grant Connect-with-Gemini access. A later OAuth provider needs a separately audited, own Google-approved client; no OAuth applications are enrolled and no existing user tokens are copied by this installer.
