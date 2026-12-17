# Ares 5.3 store packaging and Tailnet review gate

Current prepared identity is **5.3.1+6044**: splits **60441/60442/60443**,
full-private ARM64 **60444**, each upgrading the already delivered **60434**.
Windows remains **5.3.1.0**; Apple inherits **5.3.1 / 6044**. See
[current release limits](releases/5.3.1.md). Historical 6042 notes/receipts are
not changed and do not verify the final 6044 artifacts.

**5.3.1 submission hold:** opt-in shared bot turns add server-side public-history
copying, eligible images/UTF-8-document forwarding and cross-device job/link
synchronisation. Review public privacy copy and store Data safety/App Privacy
answers before submission; consent alone does not resolve those disclosures.
Compatible server support must first be published. Guided Host operations
maintenance and consent are not a standalone plugin installer and cannot install
an unpublished SHA. The parent also owns the pending core ingress/non-sharing
boundary fix and final full-suite/native/signer checks. This metadata pass does
not resolve or approve these gates.
The 5.3.0 identity/checklist below records its historical audit; it is not
5.3.1 build, publication or store approval. Existing platform policy gates
remain applicable, with final exact-head verification owned by the parent.

Scope: source review on 12 December 2026; **not approval or a legal declaration**.
Sam approved retaining embedded Tailscale in Android store builds subject to
these gates. Do not replace that approval with a Tailnet-disabled build.
The parent owns publication, public policy deployment, store forms and reviewer
gateway restoration. This document supersedes the Tailnet-omission proposal in
`STORE-53-PREFLIGHT.md`, not its other publication controls.

## Product profiles (do not conflate)

| Product | Play | Local runtime | Embedded Tailnet | GitHub upgrade identity | Parked |
|---|---|---|---|---|---|
| Android Play phone | true | false | true | false | false |
| Android Play Automotive | true | false | true | false | true |
| Existing direct/F-Droid split APK workflow | false | false | true | false | false |
| Full private/direct ARM64 runtime (`tools/android_full_candidate_profile.json`) | false | true | true | true | false |

`ARES_GITHUB_UPGRADE` selects the production package for a local-runtime build;
it is **not** an in-app GitHub updater. Ares 5.x has no in-app self-updater.
The full runtime is ARM64/unsplit and requires a verified runtime cache plus
`tools.verify_full_android_candidate`; its code cannot be substituted for
60411/60412/60413 split delivery. Do not claim the existing release.yml split
APKs include Local Hermes. A request to make the full runtime the default
public GitHub APK requires a separate parent-owned packaging/identity decision,
not silently setting localRuntime=true in the three-ABI split command.

Play invocations explicitly set matching environment/Dart flags for
`ARES_PLAY_BUILD=true`, `ARES_LOCAL_RUNTIME=false`,
`ARES_EMBEDDED_TAILSCALE=true`, and the appropriate
`ARES_PARKED_AUTOMOTIVE`. Environment `ARES_GITHUB_UPGRADE=false`;
**unset** `ARES_BUILD_PROFILE` (empty is not equivalent in Gradle).
Preserve Automotive reserved code offset, API/minSdk, parked-only manifest,
no-phone-use restrictions, pre-sign and post-sign verifier, signer pin, and
manual/no-publishing workflow. Do not upload phone AAB to Automotive.

## Source data-flow findings

- `native/tailscale/ares_tailscale.go`: `tsnet.Server`, nil Tun, no Android
  VpnService/TUN/system route. One process-wide node, selected connection owner;
  isolated owner directories for new accounts, legacy directory retained.
- Authenticated random-port IPv4 loopback SOCKS listener is real. The opening
  Go comment saying “never creates ... HTTP proxy” does not mean no proxy at
  all. The native SOCKS dialer is general; `tailnet_transport.dart` enforces the
  **Dart-side** exact saved host/port allow-list. It is not a native firewall.
- `tailnet_runtime.dart` and `tailnet_node.dart`: supported Android only;
  consent/setup and selection start it, not inclusion of the library. Since
  5.5.1 it stays running while Ares is paused/hidden (a streaming reply keeps
  its connection); on resume it restarts the chosen connection only if it is
  no longer running. No Tailnet-specific foreground service or
  battery-optimisation exemption. Other app services still need their
  existing permission/FGS review.
- Selected gateway REST/WebSocket transport uses Tailnet; browser sign-in,
  separate dashboard origins/ports, WebRTC, public Discover, radio and external
  links do not. No system-wide VPN, third-party proxy service or exit-node UI.
- `tailnet_settings.dart`: hostname `ares-android`, ephemeral false by default (5.5.1),
  control URL empty selects upstream default, custom HTTP **or** HTTPS allowed.
  Auth key goes to chosen control service and native start; Keystore-backed
  settings exclude it from SavedConnection maps/config exports. Successful UI
  registration clears the stored key; native `Server.AuthKey` cleared after
  Up. Failed setup may retain key for retry. Do not claim memory zeroisation
  of all Go/Dart copies.
- Keys/state under Android `noBackupFilesDir`; `allowBackup=false`. Forget
  attempts logout; logout failure retains settings for retry. It does not
  guarantee erasure of all local state directories or remote administrator logs.
- Shim calls `SetNoLogsNoSupport` before startup; build tags omit logtail and
  log functions discard output. This is **not zero network metadata**.
  Tailscale describes coordination public-key exchange, public IP metadata,
  direct/DERP paths and unavoidable coordination logs.[5]
  Its policy identifies device name, OS, hostname, IP, public key, version,
  access time and connection statistics; this is the service's policy, not
  proof that every field is emitted by this particular embedded build.[7]
- Custom Headscale control does not prove all DERP/STUN/DNS endpoints are
  self-hosted. No live packet capture or control-plane validation was performed.
  Encrypted node-to-node traffic is not a claim that the Hermes endpoint,
  subnet router or onward provider cannot read application content. HTTP
  remains selectable. Do not answer “all data encrypted in transit” from
  library inclusion alone.

## Store policy interpretation and owner decisions

Google's VpnService declaration applies to apps using that API; this source
uses no such API. Thus “contains Tailscale” alone is not evidence of VpnService
use. Confirm the final merged **packaged** manifest and dependencies before
answering any form, and seek Google clarification if review classifies the
feature differently. This is an engineering interpretation, not exemption or
pre-approval.[1]

Google Data safety includes SDK/library off-device transmission even when the
developer does not receive it. Optional consent, client log opt-out, and
“no developer analytics” do not independently justify “no data collected.”
Collection, sharing exceptions, optionality and encryption exclusions have
different definitions; Sam must approve mapping retained node identifiers,
IP/network metadata and gateway/provider flows to the actual form.[2]

Google prohibits self-updates outside Play and external native executable
code downloads; its interpreter wording is qualified, not a blanket Python
ban. The approved Play profile excludes this project's private CPython,
Hermes archive, llama runtime and any updater; it does not remove Tailnet.[6]

Apple 2.5.2 restricts downloaded/executed feature code and 2.4.5 requires Mac
App Store sandbox/self-contained packaging. Apple 5.4 VPN rules reference
NEVPNManager and organisation enrolment; Android userspace proof does not
establish Apple VPN eligibility. Do not add or advertise embedded Tailnet on
Apple, and keep iOS/MAS runtime installers disabled. Parent must provide live
review access without changing the inherited password or withdrawing the
current review.[3]

App Privacy answers must match actual Apple binaries and integrated partners;
do not copy Android Tailnet metadata into Apple labels, or conclude that
optional transmission automatically avoids disclosure.[8]

Apple requires an export determination even for standard/OS cryptography.
**Sam/legal decision:** determine encryption classification, exemptions,
documentation/CCATS or reporting and France/other territory obligations for
each actual platform package. Never set `ITSAppUsesNonExemptEncryption=false`
merely because a historical signing patch did so. No export answer or
territory change was made here.[4]

## Dependency/licence/crypto evidence

`native/tailscale/go.mod` pins `tailscale.com
v1.107.0-pre.0.20261207033324-dcbe4b848c05`, Go 1.27.4 and the native builder
pins NDK 28.2.13676358. The module graph contains Tailscale WireGuard-Go,
`golang.org/x/crypto`, edwards25519, ed25519consensus and gVisor; Go standard
crypto/TLS plus the app's existing Dart TLS/SSH, WebRTC, secure-storage/Tink
must be considered in per-platform export inventory. Presence in go.mod is
not proof that every indirect module (including Windows-only modules) links
on Android.

`third_party/tailscale-linked-notices.txt` records the linked-module notices;
`third_party/licenses/tailscale-BSD-3-Clause.txt` is separately packaged by
Gradle. Preserve those and existing Flutter notices, WebRTC notices and
embedded UnifiedPush LGPL source/relink obligations. Do not replace all
licences with the app's MIT label or claim this is a fresh legal audit.
The full runtime notice/CPython/OpenSSL/native-wheel closure applies to the
separate full-runtime artifact, **not** the approved Play profile. Retain
lock/source hashes and final ELF buildinfo to reconcile actual linked modules
and notices per ABI; a unit-test fixture does not supply that evidence.

## Required final-artifact checks before submission

1. Freeze integrated SHA/version 5.3.0+6041 and successful exact-head CI.
   Check split codes 60411/60412/60413 upgrade prior 60407; Play unsplit 6041;
   Automotive 1000006041. Parent must reconcile other distributed codes first.
2. Download exact successful workflow artifact, retain run/artifact/source IDs,
   ZIP and AAB SHA-256, size and production signer receipt. Run
   `scripts/verify_play_bundle.py --bundle <actual.aab>` from the final tree;
   add `--automotive` only for its separately built AAB. No `--allow-unsigned`
   for submission. An intermediate manifest never substitutes for the AAB.
3. Verifier now checks packaged native build contract, all three Tailnet ELF
   paths, exact notices, no recognised private runtime payload, no system VPN
   declarations, existing phone/Automotive permission rules, identity and signer.
   Its contract is native build configuration, **not independently decoded Dart
   AOT flags**. It records final library hashes, not reproducibility proof.
4. Inspect delivered DEX/AOT/native dependencies for private runtime/updater
   paths and review every module's manifest (verifier decodes base only).
   Check ELF ABI, alignment, locked build inputs/buildinfo, and notices against
   final strip outputs. Test installed store-like APKs for Tailnet capability,
   opt-in/offline/direct connection, consent, retry, background/resume, Forget
   and no local runtime/updater UI. Use non-production test keys, never logs.
5. Run release identity, native-flag/foundation, Play-profile, privacy gates,
   analysis and Automotive tests on integrated tree; inspect all 14 release
   note ARBs and platform visibility. This lane does not change those ARBs.
6. Parent deploys matching public privacy page, verifies in-app link and store
   URLs, approves Data safety/App Privacy/export forms and reviewer notes.
   Block submission on unresolved legal answers, unavailable review backend,
   profile mismatch, or unavailable final-artifact receipts.

## Reviewer instruction draft (parent adapts and verifies)

Android phone: “Ares connects to a user-chosen Hermes server. Use the supplied
review gateway/account for normal chat; a Tailscale account is not required.
Optional Tailnet setup is Android-only, uses an embedded per-connection
userspace node and an auth key from the reviewer's authorised tailnet; it does
not request system VPN permission or route other apps. Google Play builds do
not contain Local Hermes/CPython or an in-app updater. Do not enter a
production key into a public report.” Do not promise a review Tailnet fixture
unless parent actually provisions and verifies one. Automotive instructions
must describe parked restrictions rather than phone controls/microphone.
Apple notes must omit Android Tailnet claims and use the preserved review
credentials through the secured parent-owned submission tooling.

## Sources

[1] https://support.google.com/googleplay/android-developer/answer/12564964?hl=en
[2] https://support.google.com/googleplay/android-developer/answer/10787469?hl=en
[3] https://developer.apple.com/app-store/review/guidelines
[4] https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance
[5] https://tailscale.com/security
[6] https://support.google.com/googleplay/android-developer/answer/16559646?hl=en&visit_id=639325930039237501-3074245770&rd=2
[7] https://tailscale.com/privacy-policy
[8] https://developer.apple.com/app-store/app-privacy-details
