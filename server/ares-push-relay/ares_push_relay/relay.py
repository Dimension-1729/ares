"""Loopback push relay for hermes-mobile-app-connector -> Ares (UnifiedPush / Web Push).

Implements the three endpoints the connector POSTs to:
    POST /notify                 sealed notification envelope
    POST /devices/{id}/wake      background refresh request (Device Access)
    POST /activity               iOS Live Activity snapshot (accepted, ignored)
plus GET /health for the dashboard status probe.

Authentication: ``Authorization: Bearer <install_key>``. The relay never stores
install keys. It hashes the bearer and accepts it only if a phone registered
that ``install_id`` (sha256 hex of the key) through the authenticated
dashboard. Notification text stays sealed with the connector's preview key,
which the relay never has; it forwards the envelope unchanged to the phone.

Binds 127.0.0.1 only: the connector allows http:// solely for localhost.
"""
from __future__ import annotations

import argparse
import hashlib
import hmac
import json
import logging
import re
import socketserver
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Callable

if __package__ in (None, ""):
    sys.path.insert(0, str(__import__("pathlib").Path(__file__).resolve().parents[1]))
    from ares_push_relay.store import DeviceStore, ensure_vapid  # type: ignore
else:
    from .store import DeviceStore, ensure_vapid

logger = logging.getLogger("ares-push-relay")

DEFAULT_PORT = 8651
MAX_BODY = 16_000
# Web Push caps the encrypted record at 4096 bytes; aes128gcm adds ~103.
MAX_PUSH_PLAINTEXT = 3_800
URGENT_KINDS = {"approval", "clarify", "input", "sudo", "secret"}
VAPID_SUB = "mailto:hermes@samrusselltech.net"
_WAKE_RE = re.compile(r"^/devices/([^/]{1,256})/wake$")

# (endpoint, p256dh, auth, payload bytes, ttl, urgency) -> HTTP status from the push service
Sender = Callable[[str, str, str, bytes, int, str], int]


def webpush_sender(vapid_pem_path: str) -> Sender:
    from pywebpush import WebPushException, webpush

    def send(endpoint, p256dh, auth, payload, ttl, urgency):
        try:
            response = webpush(
                subscription_info={"endpoint": endpoint, "keys": {"p256dh": p256dh, "auth": auth}},
                data=payload,
                vapid_private_key=vapid_pem_path,
                vapid_claims={"sub": VAPID_SUB},
                ttl=ttl,
                headers={"Urgency": urgency},
                content_encoding="aes128gcm",
                timeout=8,
            )
            return getattr(response, "status_code", 201)
        except WebPushException as error:
            status = getattr(getattr(error, "response", None), "status_code", None)
            return int(status) if status else 599

    return send


def install_id_for(bearer: str) -> str:
    return hashlib.sha256(bearer.encode("utf-8")).hexdigest()


def compact_notify(install_id: str, envelope: dict) -> bytes:
    """Wrap the connector's sealed envelope for the phone; fall back to a content-free
    notice if it would not fit in one Web Push record (never truncate ciphertext)."""
    message = {"v": 1, "t": "notify", "i": install_id, "e": envelope}
    data = json.dumps(message, separators=(",", ":"), ensure_ascii=False).encode()
    if len(data) <= MAX_PUSH_PLAINTEXT:
        return data
    raw_hermes = envelope.get("hermes")
    hermes: dict = raw_hermes if isinstance(raw_hermes, dict) else {}
    # The connector controls these fields, so bound them: an oversized kind or id
    # would otherwise push the "fallback" past the Web Push record limit too.
    kind = envelope.get("kind")
    fallback = {
        "title": "Hermes Agent",
        "body": "New activity. Open Ares to view.",
        "kind": kind[:64] if isinstance(kind, str) and kind else "delivery",
        "hermes": {
            k: hermes[k] for k in ("session_id", "event_id")
            if isinstance(hermes.get(k), str) and len(hermes[k]) <= 256
        },
    }
    return json.dumps({"v": 1, "t": "notify", "i": install_id, "e": fallback}, separators=(",", ":")).encode()


# Pushes to one install go out a few at a time: one slow distributor must not
# hold every other phone behind its 8-second timeout.
FAN_OUT_CONCURRENCY = 4


class Relay:
    def __init__(self, store: DeviceStore, sender: Sender, concurrency: int = FAN_OUT_CONCURRENCY):
        self.store = store
        self.sender = sender
        self.concurrency = max(1, concurrency)
        self.stats = {"notify": 0, "wake": 0, "activity": 0, "sent": 0, "failed": 0, "pruned": 0}
        self._stats_lock = threading.Lock()

    def bump(self, key: str, by: int = 1) -> None:
        """Handler threads share ``stats``; every change goes through this lock."""
        with self._stats_lock:
            self.stats[key] += by

    def stats_snapshot(self) -> dict:
        with self._stats_lock:
            return dict(self.stats)

    def authorize(self, header: str | None) -> str | None:
        if not header or not header.startswith("Bearer "):
            return None
        bearer = header[len("Bearer "):].strip()
        if len(bearer) < 16:
            return None
        candidate = install_id_for(bearer)
        for known in self.store.install_ids():
            if known and hmac.compare_digest(candidate, known):
                return candidate
        return None

    def _send_one(self, device_id: str, device: dict, payload: bytes, urgency: str, ttl: int) -> bool:
        endpoint = device["endpoint"]
        try:
            status = self.sender(endpoint, device["p256dh"], device["auth"], payload, ttl, urgency)
        except Exception:  # noqa: BLE001 - one bad distributor must not fail the others
            logger.warning("push to %s failed: sender error", device_id[:8])
            return False
        if 200 <= status < 300:
            return True
        if status in (404, 410):
            # The distributor dropped this endpoint; the phone re-registers on next
            # pairing check. Only prune if the record still names the dead endpoint.
            if self.store.delete_if_endpoint(device_id, endpoint):
                self.bump("pruned")
        logger.warning("push to %s failed: HTTP %s", device_id[:8], status)
        return False

    def _fan_out(self, install_id: str, payload: bytes, urgency: str, ttl: int,
                 targets: "list[tuple[str, dict]] | None" = None) -> dict:
        if targets is None:
            targets = self.store.for_install(install_id)
        if not targets:
            return {"status": "no_devices"}
        if len(targets) == 1:
            results = [self._send_one(*targets[0], payload, urgency, ttl)]
        else:
            with ThreadPoolExecutor(max_workers=min(self.concurrency, len(targets))) as pool:
                results = list(pool.map(lambda t: self._send_one(t[0], t[1], payload, urgency, ttl), targets))
        sent = sum(1 for ok in results if ok)
        failed = len(results) - sent
        with self._stats_lock:
            self.stats["sent"] += sent
            self.stats["failed"] += failed
        # Only an all-failed send is a connector-visible failure.
        if sent == 0:
            return {"status": "failed", "failed": failed}
        return {"status": "sent", "sent": sent, "failed": failed}

    def notify(self, install_id: str, envelope: dict) -> dict:
        self.bump("notify")
        kind = str(envelope.get("kind") or "delivery")
        urgency = "high" if kind in URGENT_KINDS else "normal"
        ttl = 600 if kind in URGENT_KINDS else 6 * 3600
        return self._fan_out(install_id, compact_notify(install_id, envelope), urgency, ttl)

    def wake(self, install_id: str, device_id: str) -> dict:
        self.bump("wake")
        payload = json.dumps({"v": 1, "t": "wake", "i": install_id, "d": device_id[:256]},
                             separators=(",", ":")).encode()
        everyone = self.store.for_install(install_id)
        # A wake names one device. When the relay knows that device, only it is
        # woken; an id the relay never registered (the connector's own naming)
        # still reaches the install's phones, as before.
        named = [(k, v) for k, v in everyone if k == device_id]
        return self._fan_out(install_id, payload, "high", 300, targets=named or everyone)


def make_handler(relay: Relay):
    class Handler(BaseHTTPRequestHandler):
        server_version = "ares-push-relay/1"

        def log_message(self, format, *args):  # noqa: A002 - base signature; route to logging
            logger.debug("%s " + format, self.address_string(), *args)

        def _reply(self, status: int, body: dict):
            data = json.dumps(body).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _json_body(self):
            try:
                length = int(self.headers.get("Content-Length") or 0)
            except ValueError:
                return None
            if length <= 0 or length > MAX_BODY:
                return None
            try:
                value = json.loads(self.rfile.read(length))
            except ValueError:
                return None
            return value if isinstance(value, dict) else None

        def do_GET(self):
            if self.path == "/health":
                self._reply(200, {"ok": True, "devices": len(relay.store.load()), "stats": relay.stats_snapshot()})
            else:
                self._reply(404, {"error": "not_found"})

        def do_POST(self):
            path = self.path.split("?", 1)[0]
            install_id = relay.authorize(self.headers.get("Authorization"))
            if install_id is None:
                self._reply(401, {"error": "unauthorized"})
                return
            if path == "/activity":
                relay.bump("activity")
                self._reply(200, {"status": "ignored", "reason": "live_activities_unsupported"})
                return
            wake = _WAKE_RE.match(path)
            if wake:
                self._reply(200, relay.wake(install_id, wake.group(1)))
                return
            if path == "/notify":
                envelope = self._json_body()
                if envelope is None:
                    self._reply(400, {"error": "invalid_body"})
                    return
                self._reply(200, relay.notify(install_id, envelope))
                return
            self._reply(404, {"error": "not_found"})

    return Handler


class _LoopbackServer(ThreadingHTTPServer):
    """HTTPServer.server_bind() calls socket.getfqdn(), a reverse DNS lookup that hangs
    indefinitely on macOS mDNS under launchd, so the socket never reaches listen().
    The relay is loopback-only and never needs its FQDN."""

    daemon_threads = True

    def server_bind(self):
        socketserver.TCPServer.server_bind(self)
        host, port = self.server_address[:2]
        self.server_name = str(host)
        self.server_port = int(port)


def serve(port: int = DEFAULT_PORT, store: DeviceStore | None = None, sender: Sender | None = None):
    store = store or DeviceStore()
    if sender is None:
        sender = webpush_sender(str(ensure_vapid()))
    return _LoopbackServer(("127.0.0.1", port), make_handler(Relay(store, sender)))


def main(argv=None):
    parser = argparse.ArgumentParser(description=(__doc__ or "Ares push relay").splitlines()[0])
    parser.add_argument("--port", type=int, default=DEFAULT_PORT)
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args(argv)
    logging.basicConfig(
        level=logging.DEBUG if args.verbose else logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )
    httpd = serve(args.port)
    logger.info("listening on http://127.0.0.1:%d (started %s)", args.port, time.strftime("%Y-%m-%d %H:%M:%S"))
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()
