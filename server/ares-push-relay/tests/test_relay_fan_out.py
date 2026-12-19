"""Fan-out tests: targeted wake, conditional prune, bounded concurrency.

Run: python -m unittest discover -s server/ares-push-relay/tests
"""
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from ares_push_relay import relay as relay_mod  # noqa: E402
from ares_push_relay.store import DeviceStore  # noqa: E402
from test_relay import INSTALL_ID, registration  # noqa: E402


class FanOutTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.store = DeviceStore(Path(self.tmp.name))
        self.store.put("device-000a", registration(endpoint="https://push.example/up/a"))
        self.store.put("device-000b", registration(endpoint="https://push.example/up/b"))
        self.calls = []
        self.lock = threading.Lock()

    def tearDown(self):
        self.tmp.cleanup()

    def relay(self, sender, **kw):
        def recording(endpoint, *rest):
            with self.lock:
                self.calls.append(endpoint)
            return sender(endpoint, *rest)
        return relay_mod.Relay(self.store, recording, **kw)

    def test_wake_reaches_only_the_named_device(self):
        relay = self.relay(lambda *a: 201)
        result = relay.wake(INSTALL_ID, "device-000b")
        self.assertEqual(result, {"status": "sent", "sent": 1, "failed": 0})
        self.assertEqual(self.calls, ["https://push.example/up/b"])

    def test_wake_for_an_unknown_device_id_still_reaches_the_install(self):
        relay = self.relay(lambda *a: 201)
        result = relay.wake(INSTALL_ID, "connector-side-id")
        self.assertEqual(result["sent"], 2)
        self.assertEqual(sorted(self.calls), ["https://push.example/up/a", "https://push.example/up/b"])

    def test_notify_reaches_both_devices_and_keeps_aggregate_semantics(self):
        relay = self.relay(lambda endpoint, *a: 410 if endpoint.endswith("/a") else 201)
        result = relay.notify(INSTALL_ID, {"kind": "reply"})
        self.assertEqual(result, {"status": "sent", "sent": 1, "failed": 1})
        self.assertNotIn("device-000a", self.store.load())
        stats = relay.stats_snapshot()
        self.assertEqual((stats["sent"], stats["failed"], stats["pruned"]), (1, 1, 1))

    def test_a_refreshed_registration_survives_a_stale_410(self):
        def sender(endpoint, *rest):
            if endpoint.endswith("/a"):
                # The phone re-registers with a new endpoint while the old push is failing.
                self.store.put("device-000a", registration(endpoint="https://push.example/up/a2"))
                return 410
            return 201
        relay = self.relay(sender)
        relay.notify(INSTALL_ID, {"kind": "reply"})
        self.assertEqual(self.store.load()["device-000a"]["endpoint"], "https://push.example/up/a2")
        self.assertEqual(relay.stats_snapshot()["pruned"], 0)

    def test_a_slow_endpoint_does_not_hold_the_others_behind_it(self):
        for i in range(4):
            self.store.put(f"device-slow{i}", registration(endpoint=f"https://push.example/up/slow{i}"))
        started = threading.Barrier(4, timeout=5)

        def sender(endpoint, *rest):
            if "slow" in endpoint:
                started.wait()  # all four slow sends must be in flight together
                time.sleep(0.2)
            return 201

        relay = self.relay(sender, concurrency=4)
        began = time.monotonic()
        result = relay.notify(INSTALL_ID, {"kind": "reply"})
        self.assertEqual(result["sent"], 6)
        self.assertLess(time.monotonic() - began, 0.6)

    def test_all_failed_and_sender_errors_report_failed(self):
        def sender(*a):
            raise OSError("network down")
        relay = self.relay(sender)
        self.assertEqual(relay.notify(INSTALL_ID, {"kind": "reply"}), {"status": "failed", "failed": 2})
        self.assertEqual(len(self.store.load()), 2)


if __name__ == "__main__":
    unittest.main()
