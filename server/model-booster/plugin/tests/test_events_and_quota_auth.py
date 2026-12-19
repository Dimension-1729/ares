"""Event-log writes under concurrency, and where the quota token may travel."""
import json
import shutil
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from model_booster import runtime


class EventLogTests(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp(prefix="mb-ev-"))
        self.addCleanup(shutil.rmtree, self.home, True)
        runtime.data_dir(self.home).mkdir(parents=True, exist_ok=True)

    def test_concurrent_appends_keep_every_event_and_a_whole_file(self):
        def writer(n):
            for i in range(25):
                runtime.append_event({"w": n, "i": i}, home=self.home)

        threads = [threading.Thread(target=writer, args=(n,)) for n in range(4)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        events = runtime.read_events(limit=1000, home=self.home)
        expected = min(100, runtime.MAX_EVENTS)
        self.assertEqual(len(events), expected)
        path = runtime.data_dir(self.home) / "events.jsonl"
        for line in path.read_text().splitlines():
            json.loads(line)  # never a torn line
        self.assertEqual([p.name for p in path.parent.glob(".events-*.tmp")], [])


class TokenUrlTests(unittest.TestCase):
    def test_token_url_policy(self):
        allowed = ["https://quota.example/api/quota", "http://127.0.0.1:8644/api/quota",
                   "http://localhost:8644/api/quota", "http://[::1]:8644/api/quota"]
        refused = ["http://quota.example/api/quota", "http://192.168.1.5:8644/api/quota",
                   "ftp://127.0.0.1/x", "https:///nohost"]
        for url in allowed:
            self.assertTrue(runtime.token_url_allowed(url), url)
        for url in refused:
            self.assertFalse(runtime.token_url_allowed(url), url)

    def test_strict_loopback_literals_and_hostnames(self):
        allowed = ["127.0.0.1", "127.2.3.4", "[::1]", "localhost", "LOCALHOST"]
        refused = ["127.quota.example", "127.0.0.1.example", "127.evil.invalid",
                   "127.0.0.999", "127.1", "127.000.000.001", "2130706433",
                   "0x7f000001", "localhost.example", "localhost.",
                   "127.0.0.1%2eexample", "127.0.0.1%00.example", "[::1%25eth0]",
                   "127.0.0.1:bad", "[::1", "",
                   "127.\n0.0.1", "127.\t0.0.1", " localhost", "127.0.0.1\\evil"]
        for host in allowed:
            with self.subTest(host=host):
                self.assertTrue(runtime.token_url_allowed(f"http://{host}/quota"))
        for host in refused:
            with self.subTest(host=host):
                self.assertFalse(runtime.token_url_allowed(f"http://{host}/quota"))
        self.assertFalse(runtime.token_url_allowed("http://localhost@quota.example/quota"))
        self.assertTrue(runtime.token_url_allowed("https://127.quota.example/quota"))

    def test_insecure_remote_url_never_sends_the_token(self):
        home = Path(tempfile.mkdtemp(prefix="mb-tok-"))
        self.addCleanup(shutil.rmtree, home, True)
        token = home / "token"
        token.write_text("secret-token")
        snap = runtime.fetch_usage({"url": "http://quota.example.invalid/api/quota",
                                    "token_file": str(token)}, home)
        self.assertFalse(snap.ok)
        self.assertIn("plain HTTP", snap.error)


class _Recorder(BaseHTTPRequestHandler):
    seen = []
    redirect_to = None

    def log_message(self, *a):
        pass

    def do_GET(self):
        type(self).seen.append((self.server.server_address[1], self.path, self.headers.get("Authorization")))
        if self.path == "/start" and type(self).redirect_to:
            self.send_response(302)
            self.send_header("Location", type(self).redirect_to)
            self.end_headers()
            return
        body = b'{"providers": {}}'
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


class RedirectAuthTests(unittest.TestCase):
    def serve(self):
        server = ThreadingHTTPServer(("127.0.0.1", 0), _Recorder)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        return server.server_address[1]

    def test_authorization_is_dropped_on_a_cross_origin_redirect(self):
        _Recorder.seen = []
        first, second = self.serve(), self.serve()
        _Recorder.redirect_to = f"http://127.0.0.1:{second}/landing"
        home = Path(tempfile.mkdtemp(prefix="mb-redir-"))
        self.addCleanup(shutil.rmtree, home, True)
        token = home / "token"
        token.write_text("secret-token")
        runtime.fetch_usage({"url": f"http://127.0.0.1:{first}/start", "token_file": str(token)}, home)
        by_port = {port: auth for port, _, auth in _Recorder.seen}
        self.assertEqual(by_port[first], "Bearer secret-token")
        self.assertIn(second, by_port)
        self.assertIsNone(by_port[second])

    def test_authorization_is_kept_on_a_same_origin_redirect(self):
        _Recorder.seen = []
        port = self.serve()
        _Recorder.redirect_to = f"http://127.0.0.1:{port}/landing"
        home = Path(tempfile.mkdtemp(prefix="mb-same-"))
        self.addCleanup(shutil.rmtree, home, True)
        token = home / "token"
        token.write_text("secret-token")
        runtime.fetch_usage({"url": f"http://127.0.0.1:{port}/start", "token_file": str(token)}, home)
        self.assertEqual([auth for _, _, auth in _Recorder.seen], ["Bearer secret-token"] * 2)


if __name__ == "__main__":
    unittest.main()
