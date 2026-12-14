# Browser sign-in on a phone

A gateway gated by an identity provider (self-hosted OIDC such as Authentik or
Keycloak, or Nous Portal) is signed in to through the gateway's native flow:
`/auth/native/authorize` → the provider → `/auth/callback` → a redirect to
`http://127.0.0.1:<port>/callback`, a listener inside Ares, which then redeems
the one-time code at `/auth/native/token`.

## Why the page opens inside Ares on Android and iOS

That last redirect only works while Ares is running. With the sign-in in the
system browser the phone suspends Ares, and sooner still when the person opens
an authenticator app to read a one-time code. The browser then waits on the
callback with its loading bar showing, and nothing more happens until the
person happens to switch back to Ares.

Measured on a stock Android 15 emulator with the fixture below: with Ares two
apps back for 90 seconds its process was frozen (`cgroup.freeze` = 1); the
gateway issued the code and redirected to the loopback address, and Chrome sat
on the one-time-code page, still loading, for the minute it was watched. The
code was only redeemed once Ares was brought to the front.

So on Android and iOS the sign-in page is shown in a web view inside Ares
(`lib/nextgen/ui/sign_in_web_page.dart`):

- Ares stays the app in front while the person signs in, and a person who
  leaves for an authenticator app comes back to the same page.
- The page takes the callback address from the navigation itself and never
  loads it, so nothing has to reach the listener.
- The address bar line shows which host the page is on, with an open padlock
  on plain http.
- Cookies stay in the web view, so the next sign-in passes straight through
  while the provider still knows the person. Signing out of a gateway in Ares
  clears them.
- The button at the top right hands the same sign-in to the default browser,
  for a provider that refuses embedded pages, a passkey, or a link sent by
  e-mail.

macOS, Windows and Linux keep the system browser: a computer does not suspend
the app, and the browser has the saved passwords, passkeys and sessions.

## When the sign-in expires

- A token with a refresh token is renewed 60 seconds before it expires, and
  again after a 401. The renewal carries the connection's custom headers.
- A token without one cannot be renewed: when it expires the chat shows
  **Your sign-in expired** with **Sign in**, which goes straight to the sign-in
  for that gateway.
- How long a sign-in lasts is the provider's decision. Hermes keeps the
  provider's ID token as the session, so the session ends when that token does,
  and a refresh token is only issued when the provider is asked for one.
  authentik 2024.2 and later issues one only when the client requests the
  `offline_access` scope and the provider has the `offline_access` scope
  mapping selected ([release notes](https://docs.goauthentik.io/releases/2024.2)),
  so add it in both places:

  ```yaml
  dashboard:
    oauth:
      provider: self-hosted
      self_hosted:
        scopes: "openid profile email offline_access"
  ```

## Checking it on an emulator

`tool/oidc_sign_in_fixture.py` stands in for a gated gateway and its provider
(any username and password, one-time code `123456`, no real credentials):

```bash
python3 tool/oidc_sign_in_fixture.py 9133 45   # port, token lifetime in seconds
flutter build apk --debug --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

In Ares connect to `10.0.2.2:9133` and sign in. The fixture prints each request
with a timestamp: a completed sign-in ends with `token ISSUED`.

To see the system-browser failure, use the browser button on the sign-in page,
freeze Ares as the phone would after a while in the background, then finish the
sign-in in Chrome:

```bash
adb shell am freeze com.hermesagent.hermes_android.dev
```
