"""Relay tests: stdlib only, real HTTP over loopback, fake push sender.

Run: python -m unittest discover -s server/ares-push-relay/tests
"""
import base64
import hashlib
import json
import os
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from ares_push_relay import relay as relay_mod  # noqa: E402
from ares_push_relay.store import DeviceStore, StoreError, vapid_public_key  # noqa: E402

INSTALL_KEY = "k" * 43
INSTALL_ID = hashlib.sha256(INSTALL_KEY.encode()).hexdigest()


def b64u(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def registration(**over):
    body = {
        "install_id": INSTALL_ID,
        "endpoint": "https://push.example/up/abc",
        "p256dh": b64u(b"\x04" + b"\x01" * 64),
        "auth": b64u(b"\x02" * 16),
        "name": "Pixel",
    }
    body.update(over)
    return body


class StoreTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.store = DeviceStore(self.root)

    def tearDown(self):
        self.tmp.cleanup()

    def test_put_load_delete_and_permissions(self):
        self.store.put("device-0001", registration())
        self.assertEqual(self.store.install_ids(), {INSTALL_ID})
        self.assertEqual(oct(os.stat(self.store.path).st_mode & 0o777), "0o600")
        self.assertTrue(self.store.delete("device-0001"))
        self.assertEqual(self.store.load(), {})

    def test_rejects_bad_fields_without_echoing_them(self):
        cases = {
            "install_id": registration(install_id="nothex"),
            "endpoint": registration(endpoint="http://insecure.example"),
            "p256dh": registration(p256dh=b64u(b"\x04" * 10)),
            "auth": registration(auth="!!!"),
        }
        for field, body in cases.items():
            with self.assertRaises(StoreError) as ctx:
                self.store.put("device-0001", body)
            self.assertEqual(str(ctx.exception), field)
        with self.assertRaises(StoreError):
            self.store.put("x", registration())  # device id too short

    def test_damaged_entries_are_ignored(self):
        self.store.put("device-0001", registration())
        devices = json.loads(self.store.path.read_text())
        devices["broken"] = "not a dict"
        self.store.path.write_text(json.dumps(devices))
        self.assertEqual(self.store.install_ids(), {INSTALL_ID})
        self.assertEqual([k for k, _ in self.store.for_install(INSTALL_ID)], ["device-0001"])

    def test_vapid_key_is_stable_uncompressed_p256(self):
        first = vapid_public_key(self.root)
        second = vapid_public_key(self.root)
        self.assertEqual(first, second)
        raw = base64.urlsafe_b64decode(first + "=" * (-len(first) % 4))
        self.assertEqual(len(raw), 65)
        self.assertEqual(raw[0], 4)


class RelayHttpTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.store = DeviceStore(Path(self.tmp.name))
        self.sent = []
        self.status = 201

        def sender(endpoint, p256dh, auth, payload, ttl, urgency):
            self.sent.append({"endpoint": endpoint, "payload": json.loads(payload), "size": len(payload),
                              "ttl": ttl, "urgency": urgency})
            return self.status

        self.httpd = relay_mod.serve(0, store=self.store, sender=sender)
        self.port = self.httpd.server_address[1]
        threading.Thread(target=self.httpd.serve_forever, daemon=True).start()

    def tearDown(self):
        self.httpd.shutdown()
        self.httpd.server_close()
        self.tmp.cleanup()

    def post(self, path, body, key: "str | None" = INSTALL_KEY):
        data = json.dumps(body).encode()
        request = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}", data=data, method="POST",
                                         headers={"Content-Type": "application/json",
                                                  **({"Authorization": f"Bearer {key}"} if key else {})})
        try:
            with urllib.request.urlopen(request, timeout=5) as response:
                return response.status, json.loads(response.read())
        except urllib.error.HTTPError as error:
            return error.code, json.loads(error.read())

    def sealed_envelope(self, kind="reply"):
        return {"title": "Hermes Agent", "body": "New activity. Open Hermes Agent to view.", "kind": kind,
                "hermes": {"session_id": "s1", "sealed": {"v": 1, "data": "QUJD" * 200}, "event_id": "e" * 64}}

    def test_unknown_install_key_is_refused(self):
        status, _ = self.post("/notify", self.sealed_envelope())
        self.assertEqual(status, 401)  # nothing registered yet
        self.store.put("device-0001", registration())
        status, _ = self.post("/notify", self.sealed_envelope(), key="wrong" * 8)
        self.assertEqual(status, 401)
        status, _ = self.post("/notify", self.sealed_envelope(), key=None)
        self.assertEqual(status, 401)
        self.assertEqual(self.sent, [])

    def test_notify_forwards_the_sealed_envelope_unchanged(self):
        self.store.put("device-0001", registration())
        envelope = self.sealed_envelope("reply")
        status, body = self.post("/notify", envelope)
        self.assertEqual((status, body["status"]), (200, "sent"))
        self.assertEqual(len(self.sent), 1)
        message = self.sent[0]["payload"]
        self.assertEqual(message["t"], "notify")
        self.assertEqual(message["i"], INSTALL_ID)
        self.assertEqual(message["e"], envelope)  # relay never alters or opens it
        self.assertEqual(self.sent[0]["urgency"], "normal")

    def test_approvals_are_urgent_with_short_ttl(self):
        self.store.put("device-0001", registration())
        self.post("/notify", self.sealed_envelope("approval"))
        self.assertEqual(self.sent[0]["urgency"], "high")
        self.assertEqual(self.sent[0]["ttl"], 600)

    def test_oversized_envelope_degrades_to_content_free_notice(self):
        self.store.put("device-0001", registration())
        big = self.sealed_envelope()
        big["hermes"]["sealed"]["data"] = "A" * 6000
        self.post("/notify", big)
        message = self.sent[0]["payload"]
        self.assertLessEqual(self.sent[0]["size"], relay_mod.MAX_PUSH_PLAINTEXT)
        self.assertNotIn("sealed", message["e"]["hermes"])
        self.assertEqual(message["e"]["hermes"]["session_id"], "s1")

    def test_oversized_kind_and_ids_still_fit_one_record(self):
        self.store.put("device-0001", registration())
        big = self.sealed_envelope("x" * 9000)
        big["hermes"]["session_id"] = "s" * 3000
        self.post("/notify", big)
        message = self.sent[0]["payload"]
        self.assertLessEqual(self.sent[0]["size"], relay_mod.MAX_PUSH_PLAINTEXT)
        self.assertEqual(len(message["e"]["kind"]), 64)
        self.assertNotIn("session_id", message["e"]["hermes"])

    def test_bad_content_length_is_rejected_cleanly(self):
        import http.client

        self.store.put("device-0001", registration())
        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=5)
        conn.putrequest("POST", "/notify")
        conn.putheader("Authorization", f"Bearer {INSTALL_KEY}")
        conn.putheader("Content-Length", "abc")
        conn.endheaders()
        response = conn.getresponse()
        self.assertEqual(response.status, 400)
        self.assertEqual(json.loads(response.read()), {"error": "invalid_body"})
        conn.close()

    def test_wake_and_activity(self):
        self.store.put("device-0001", registration())
        status, body = self.post("/devices/phone-1/wake", {})
        self.assertEqual((status, body["status"]), (200, "sent"))
        self.assertEqual(self.sent[-1]["payload"], {"v": 1, "t": "wake", "i": INSTALL_ID, "d": "phone-1"})
        status, body = self.post("/activity", {"anything": True})
        self.assertEqual((status, body["status"]), (200, "ignored"))
        self.assertEqual(len(self.sent), 1)

    def test_gone_endpoint_is_pruned_and_reported_failed(self):
        self.store.put("device-0001", registration())
        self.status = 410
        status, body = self.post("/notify", self.sealed_envelope())
        self.assertEqual((status, body["status"]), (200, "failed"))
        self.assertEqual(self.store.load(), {})

    def test_health(self):
        with urllib.request.urlopen(f"http://127.0.0.1:{self.port}/health", timeout=5) as response:
            self.assertTrue(json.loads(response.read())["ok"])


class WebPushCryptoTests(unittest.TestCase):
    """The relay's real encoder must produce RFC 8291 aes128gcm that a UnifiedPush
    receiver holding (private key, auth secret) can open - what the phone does."""

    def test_pywebpush_payload_decrypts_with_receiver_keys(self):
        import http_ece
        from cryptography.hazmat.primitives import serialization
        from cryptography.hazmat.primitives.asymmetric import ec
        from pywebpush import WebPusher

        receiver = ec.generate_private_key(ec.SECP256R1())
        public = receiver.public_key().public_bytes(
            serialization.Encoding.X962, serialization.PublicFormat.UncompressedPoint)
        auth = os.urandom(16)
        message = relay_mod.compact_notify(INSTALL_ID, {"kind": "reply", "hermes": {"sealed": {"v": 1, "data": "QQ=="}}})
        pusher = WebPusher({"endpoint": "https://push.example/x", "keys": {"p256dh": b64u(public), "auth": b64u(auth)}})
        encoded = pusher.encode(message, content_encoding="aes128gcm")
        plaintext = http_ece.decrypt(encoded["body"], private_key=receiver, auth_secret=auth, version="aes128gcm")
        self.assertEqual(json.loads(plaintext)["e"]["hermes"]["sealed"]["data"], "QQ==")
        self.assertLessEqual(len(encoded["body"]), 4096)


if __name__ == "__main__":
    unittest.main()
