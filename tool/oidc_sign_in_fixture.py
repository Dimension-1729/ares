#!/usr/bin/env python3
"""A stand-in for a Hermes gateway Webapp gated by self-hosted OIDC, for emulator checks.

Follows hermes_cli/dashboard_auth/routes.py closely enough for a native client:
/api/status, /auth/native/authorize -> "identity provider" (password, then a one-time code)
-> /auth/callback -> loopback redirect, /auth/native/token (PKCE S256, single use),
/auth/native/refresh (always 401: no refresh token, like an IdP without offline_access),
/api/auth/me and /api/auth/ws-ticket (bearer; tokens live TOKEN_TTL seconds).

No real credentials: any username/password, one-time code 123456. Every request is logged
to stdout with a monotonic timestamp so the order of events on the phone can be read back.
"""
from __future__ import annotations

import base64
import hashlib
import json
import secrets
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlencode, urlparse

TOKEN_TTL = int(sys.argv[2]) if len(sys.argv) > 2 else 60
PENDING: dict[str, dict] = {}   # broker -> {challenge, redirect_uri, state}
CODES: dict[str, str] = {}      # gateway code -> challenge
TOKENS: dict[str, float] = {}   # access token -> expiry
T0 = time.monotonic()


def log(msg: str) -> None:
    print(f"[{time.monotonic() - T0:8.2f}] {msg}", flush=True)


PAGE = """<!doctype html><meta name=viewport content="width=device-width,initial-scale=1">
<title>{title}</title><body style="font-family:sans-serif;padding:24px">
<h2>{title}</h2><form method=post action="{action}">
<input type=hidden name=broker value="{broker}">
{fields}<p><button id=go style="font-size:20px;padding:10px 24px">{button}</button></form>"""


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):  # quiet the default access log
        pass

    def _send(self, code, body=b"", ctype="application/json", headers=None):
        if isinstance(body, (dict, list)):
            body = json.dumps(body).encode()
        elif isinstance(body, str):
            body = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def _redirect(self, url):
        self._send(302, b"", headers={"Location": url})

    def _bearer_ok(self):
        auth = self.headers.get("Authorization", "")
        token = auth[7:] if auth.startswith("Bearer ") else ""
        return TOKENS.get(token, 0) > time.time()

    def do_GET(self):
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        ua = "webview" if "; wv)" in self.headers.get("User-Agent", "") else "browser/other"
        log(f"GET  {u.path} ({ua})")
        if u.path == "/api/status":
            return self._send(200, {
                "version": "1.0.0", "release_date": "2026-12-08", "gateway_running": True,
                "gateway_state": "running", "auth_required": True,
                "auth_providers": ["self-hosted"], "auth_flows": ["native_pkce"], "profiles": []})
        if u.path == "/auth/native/authorize":
            if q.get("code_challenge_method") != "S256" or not q.get("code_challenge"):
                return self._send(400, {"detail": "bad challenge"})
            r = urlparse(q.get("redirect_uri", ""))
            if r.scheme != "http" or r.hostname != "127.0.0.1":
                return self._send(400, {"detail": "native redirect_uri must be loopback"})
            broker = secrets.token_urlsafe(16)
            PENDING[broker] = {"challenge": q["code_challenge"],
                               "redirect_uri": q["redirect_uri"], "state": q.get("state", "")}
            return self._redirect(f"/idp/login?broker={broker}")
        if u.path == "/idp/login":
            return self._send(200, PAGE.format(
                title="Fixture IdP: sign in", action="/idp/login", broker=q.get("broker", ""),
                button="Continue",
                fields='<p><input name=username value="ahmad"><p><input name=password type=password value="x">'),
                "text/html")
        if u.path == "/idp/otp":
            return self._send(200, PAGE.format(
                title="Fixture IdP: one-time code", action="/idp/otp", broker=q.get("broker", ""),
                button="Verify",
                fields='<p><input name=otp inputmode=numeric value="123456">'), "text/html")
        if u.path == "/auth/callback":
            pending = PENDING.pop(q.get("broker", ""), None)
            if pending is None:
                return self._send(400, {"detail": "This sign-in has expired."})
            code = secrets.token_urlsafe(16)
            CODES[code] = pending["challenge"]
            sep = "&" if "?" in pending["redirect_uri"] else "?"
            target = pending["redirect_uri"] + sep + urlencode({"code": code, "state": pending["state"]})
            log(f"     -> code issued, redirecting to {pending['redirect_uri']}")
            return self._redirect(target)
        if u.path == "/api/auth/me":
            if not self._bearer_ok():
                return self._send(401, {"error": "session_expired", "detail": "Unauthorized"})
            return self._send(200, {"user_id": "ahmad", "email": "ahmad@example.test",
                                    "display_name": "Ahmad", "provider": "self-hosted"})
        if u.path.startswith("/api/"):
            if not self._bearer_ok():
                return self._send(401, {"error": "session_expired", "detail": "Unauthorized"})
            return self._send(200, {})
        return self._send(404, {"detail": "Not found"})

    def do_POST(self):
        u = urlparse(self.path)
        raw = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
        log(f"POST {u.path}")
        if u.path == "/idp/login":
            form = {k: v[0] for k, v in parse_qs(raw).items()}
            return self._redirect(f"/idp/otp?broker={form.get('broker', '')}")
        if u.path == "/idp/otp":
            form = {k: v[0] for k, v in parse_qs(raw).items()}
            if form.get("otp") != "123456":
                return self._redirect(f"/idp/otp?broker={form.get('broker', '')}")
            return self._redirect(f"/auth/callback?broker={form.get('broker', '')}&code=idp&state=idp")
        if u.path == "/auth/native/token":
            body = json.loads(raw or "{}")
            challenge = CODES.pop(body.get("code", ""), None)
            digest = hashlib.sha256(body.get("code_verifier", "").encode()).digest()
            if challenge is None or base64.urlsafe_b64encode(digest).rstrip(b"=").decode() != challenge:
                log("     -> token REFUSED")
                return self._send(400, {"detail": "Invalid or expired authorization code."})
            token = secrets.token_urlsafe(24)
            TOKENS[token] = time.time() + TOKEN_TTL
            log(f"     -> token ISSUED (expires in {TOKEN_TTL}s)")
            return self._send(200, {"access_token": token, "refresh_token": "", "token_type": "Bearer",
                                    "expires_at": int(time.time() + TOKEN_TTL),
                                    "provider": "self-hosted", "user_id": "ahmad"})
        if u.path == "/auth/native/refresh":
            return self._send(401, {"error": "session_expired",
                                    "detail": "Refresh token expired or invalid; start a new sign-in."})
        if u.path.startswith("/api/"):
            if not self._bearer_ok():
                return self._send(401, {"error": "session_expired", "detail": "Unauthorized"})
            if u.path == "/api/auth/ws-ticket":
                return self._send(200, {"ticket": secrets.token_urlsafe(8)})
            return self._send(200, {})
        return self._send(404, {"detail": "Not found"})


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 9120
    log(f"fixture gateway on 0.0.0.0:{port}, token ttl {TOKEN_TTL}s")
    ThreadingHTTPServer(("0.0.0.0", port), H).serve_forever()
