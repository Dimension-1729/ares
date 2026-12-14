"""ares_browser_view dashboard router with a fake Camofox (the ``_request`` seam).

Needs FastAPI (the Hermes dashboard's own dependency); skipped where it is not installed. Run with
the Python that runs Hermes, e.g. ``~/.hermes/hermes-agent/venv/bin/python -m unittest
python_tests/test_ares_browser_view_plugin.py``.
"""
import importlib.util
import struct
import sys
import unittest
import zlib
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
API_FILE = REPO_ROOT / "hermes_plugins" / "ares_browser_view" / "dashboard" / "plugin_api.py"

try:
    from fastapi import FastAPI
    from fastapi.testclient import TestClient
except Exception:  # noqa: BLE001 - optional dependency of this test only
    FastAPI = None  # type: ignore[assignment]

PREFIX = "/api/plugins/ares_browser_view"
USER = "hermes_testuser01"


def _png(width: int, height: int) -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    raw = b"".join(b"\x00" + b"\x7f\x7f\x7f" * width for _ in range(height))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


class FakeCamofox:
    """Records every call; answers like camofox-browser's REST API."""

    def __init__(self, module):
        self.module = module
        self.calls: list[tuple[str, str, dict, dict]] = []
        self.tabs = [{"tabId": "tab-1", "targetId": "tab-1", "url": "https://example.com/", "title": "Example",
                      "listItemId": "task_x"}]
        self.png = _png(64, 36)
        self.coordinates_supported = True
        self.viewport: list[int | float] = [1280, 720]
        self.element_at_point = True
        self.down = False

    def __call__(self, method, path, *, query=None, body=None, raw=False):
        self.calls.append((method, path, dict(query or {}), dict(body or {})))
        if self.down:
            raise self.module.CamofoxUnavailable("Camofox is not reachable from Hermes.", 503)
        user = (query or {}).get("userId") or (body or {}).get("userId")
        if path == "/health":
            return {"ok": True, "browserRunning": True}
        if path == "/tabs":
            return {"running": True, "tabs": self.tabs if user == USER else []}
        if user != USER:
            raise self.module.CamofoxUnavailable("Camofox answered HTTP 404.", 404, 404)
        if path.endswith("/screenshot"):
            return self.png
        if path.endswith("/evaluate"):
            expression = body["expression"]
            if "innerWidth" in expression and "elementFromPoint" not in expression:
                return {"ok": True, "result": self.viewport}
            if "elementFromPoint" in expression:
                return {"ok": True, "result": self.element_at_point}
            return {"ok": True, "result": None}
        if path.endswith("/click") and "coordinates" in body and not self.coordinates_supported:
            raise self.module.CamofoxUnavailable("Camofox answered HTTP 400.", 502, 400)
        return {"ok": True}

    def posts(self, suffix):
        return [c for c in self.calls if c[0] == "POST" and c[1].endswith(suffix)]


@unittest.skipIf(FastAPI is None, "fastapi is not installed")
class BrowserViewApiTest(unittest.TestCase):
    def setUp(self):
        spec = importlib.util.spec_from_file_location("ares_browser_view_api_under_test", API_FILE)
        self.api = importlib.util.module_from_spec(spec)
        sys.modules[spec.name] = self.api
        self.addCleanup(sys.modules.pop, spec.name, None)
        spec.loader.exec_module(self.api)
        self.secrets = {"CAMOFOX_URL": "http://camofox.test:9377", "CAMOFOX_USER_ID": USER}
        self.api._secret = lambda name: self.secrets.get(name, "")
        self.api._camofox_config = lambda: {}
        self.fake = FakeCamofox(self.api)
        self.api._request = self.fake
        app = FastAPI()
        app.include_router(self.api.router, prefix=PREFIX)
        self.client = TestClient(app)

    def _input(self, **body):
        return self.client.post(f"{PREFIX}/tabs/tab-1/input", json=body)

    # ---- identity ------------------------------------------------------------------------

    def test_profile_identity_matches_the_camofox_plugin_derivation(self):
        import uuid
        self.secrets.pop("CAMOFOX_USER_ID")
        self.api._hermes_home = lambda: "/home/u/.hermes"
        expected = "hermes_" + uuid.uuid5(
            uuid.NAMESPACE_URL, "camofox-user:/home/u/.hermes/browser_auth/camofox").hex[:10]
        self.assertEqual(self.api.profile_user_id(), expected)
        self.api._camofox_config = lambda: {"user_id": "shared-browser"}
        self.assertEqual(self.api.profile_user_id(), "shared-browser")

    def test_the_client_cannot_name_a_camofox_user(self):
        self.assertEqual(self._input(type="back", owner="hermes_someone_else").status_code, 404)
        self.assertEqual(self.client.get(f"{PREFIX}/tabs/tab-1/frame", params={"owner": "x"}).status_code, 404)
        self.assertEqual(self.fake.posts("/back"), [])
        # Every forwarded call carries the server-derived id only.
        self._input(type="back")
        self.assertEqual(self.fake.posts("/back")[0][3], {"userId": USER})

    # ---- status / tabs -------------------------------------------------------------------

    def test_status_reports_an_unconfigured_or_unreachable_browser_without_failing(self):
        self.assertEqual(self.client.get(f"{PREFIX}/status").json()["reachable"], True)
        self.fake.down = True
        body = self.client.get(f"{PREFIX}/status").json()
        self.assertEqual((body["configured"], body["reachable"]), (True, False))
        self.secrets["CAMOFOX_URL"] = ""
        body = self.client.get(f"{PREFIX}/status").json()
        self.assertEqual((body["configured"], body["reachable"], body["engine"]), (False, False, "camofox"))

    def test_tabs_lists_only_safe_fields_with_an_owner_token(self):
        self.fake.tabs.append({"tabId": "../evil", "url": "https://x.test", "title": "bad id"})
        self.fake.tabs.append({"tabId": "tab-2", "url": "u" * 5000, "title": "t" * 900})
        tabs = self.client.get(f"{PREFIX}/tabs").json()["tabs"]
        self.assertEqual([t["id"] for t in tabs], ["tab-1", "tab-2"])
        self.assertEqual(tabs[0], {"id": "tab-1", "owner": "profile", "url": "https://example.com/",
                                   "title": "Example"})
        self.assertLessEqual(len(tabs[1]["url"]), 2048)
        self.assertLessEqual(len(tabs[1]["title"]), 300)
        self.assertNotIn(USER, str(tabs))

    def test_tabs_when_camofox_is_down_is_a_503(self):
        self.fake.down = True
        self.assertEqual(self.client.get(f"{PREFIX}/tabs").status_code, 503)

    # ---- frames --------------------------------------------------------------------------

    def test_frame_is_a_picture_with_size_and_etag_and_304_when_unchanged(self):
        first = self.client.get(f"{PREFIX}/tabs/tab-1/frame", params={"w": 640})
        self.assertEqual(first.status_code, 200)
        self.assertIn(first.headers["content-type"], ("image/jpeg", "image/png"))
        self.assertEqual(first.headers["x-ares-frame-size"], "64x36")
        self.assertEqual(first.headers["cache-control"], "no-store")
        again = self.client.get(f"{PREFIX}/tabs/tab-1/frame", params={"w": 640},
                                headers={"If-None-Match": first.headers["etag"]})
        self.assertEqual((again.status_code, again.content), (304, b""))
        self.fake.png = _png(64, 40)
        changed = self.client.get(f"{PREFIX}/tabs/tab-1/frame", params={"w": 640},
                                  headers={"If-None-Match": first.headers["etag"]})
        self.assertEqual(changed.status_code, 200)
        self.assertEqual(changed.headers["x-ares-frame-size"], "64x40")

    def test_frame_refuses_non_pictures_bad_ids_and_bad_widths(self):
        self.fake.png = b"<html>not a picture</html>"
        self.assertEqual(self.client.get(f"{PREFIX}/tabs/tab-1/frame").status_code, 502)
        self.assertEqual(self.client.get(f"{PREFIX}/tabs/bad%20id/frame").status_code, 400)
        self.assertEqual(self.client.get(f"{PREFIX}/tabs/tab-1/frame", params={"w": 99999}).status_code, 422)

    def test_png_size_reads_only_real_png_headers(self):
        self.assertEqual(self.api.png_size(_png(3, 2)), (3, 2))
        self.assertIsNone(self.api.png_size(b"\x89PNG\r\n\x1a\n" + b"\x00" * 4))
        self.assertIsNone(self.api.png_size(b"JFIF" * 10))

    # ---- input ---------------------------------------------------------------------------

    def test_click_scales_fractions_to_the_page_viewport(self):
        self.assertEqual(self._input(type="click", x=0.5, y=0.25).status_code, 200)
        click = self.fake.posts("/click")[0][3]
        self.assertEqual(click, {"userId": USER, "coordinates": {"x": 640.0, "y": 180.0}})

    def test_invalid_viewport_never_becomes_a_guessed_click(self):
        for dimensions in ([0, 720], [True, 720], [float('inf'), 720], [0.5, 720]):
            with self.subTest(dimensions=dimensions):
                self.fake.viewport = list(dimensions)
                self.assertEqual(self._input(type="click", x=0.5, y=0.5).status_code, 502)
        self.assertEqual(self.fake.posts("/click"), [])

    def test_last_pixel_fraction_is_clamped_inside_the_css_viewport(self):
        self.assertEqual(self._input(type="click", x=1, y=1).status_code, 200)
        self.assertEqual(self.fake.posts("/click")[0][3]["coordinates"], {"x": 1279.0, "y": 719.0})

    def test_old_camofox_never_replaces_a_point_with_an_element_centre_click(self):
        self.fake.coordinates_supported = False
        self.assertEqual(self._input(type="click", x=0.5, y=0.5).status_code, 200)
        clicks = self.fake.posts("/click")
        self.assertEqual(len(clicks), 1)
        self.assertEqual(clicks[0][3]["coordinates"], {"x": 640.0, "y": 360.0})
        self.assertFalse(any("selector" in call[3] for call in clicks))
        # DOM event geometry is exercised against a real browser separately;
        # this transport fixture only proves scope and no centre-click fallback.
        self.assertEqual(len(self.fake.posts("/evaluate")), 2)
        self.assertTrue(all(call[3]["userId"] == USER for call in self.fake.posts("/evaluate")))

    def test_click_on_nothing_is_reported_not_forwarded(self):
        self.fake.coordinates_supported = False
        self.fake.element_at_point = False
        self.assertEqual(self._input(type="click", x=0.1, y=0.1).status_code, 409)
        self.assertEqual(len(self.fake.posts("/click")), 1)  # only the refused coordinates attempt

    def test_click_needs_both_coordinates_inside_the_frame(self):
        self.assertEqual(self._input(type="click", x=0.5).status_code, 400)
        self.assertEqual(self._input(type="click", x=1.5, y=0.5).status_code, 422)
        self.assertEqual(self._input(type="click", x=-0.1, y=0.5).status_code, 422)
        self.assertEqual(self.fake.posts("/click"), [])

    def test_type_goes_to_the_focused_element_as_keystrokes(self):
        self.assertEqual(self._input(type="type", text="hello").status_code, 200)
        self.assertEqual(self.fake.posts("/type")[0][3], {"userId": USER, "text": "hello", "mode": "keyboard"})
        self.assertEqual(self._input(type="type").status_code, 400)
        self.assertEqual(self._input(type="type", text="x" * 2001).status_code, 422)

    def test_press_takes_only_the_listed_keys(self):
        self.assertEqual(self._input(type="press", key="Enter").status_code, 200)
        for key in ("F5", "Control+L", "Meta+Q", "", "a"):
            self.assertEqual(self._input(type="press", key=key).status_code, 400, key)
        self.assertEqual([c[3]["key"] for c in self.fake.posts("/press")], ["Enter"])

    def test_scroll_maps_the_sign_to_a_direction(self):
        self._input(type="scroll", dy=300)
        self._input(type="scroll", dy=-120)
        self._input(type="scroll", dy=0)
        self.assertEqual([(c[3]["direction"], c[3]["amount"]) for c in self.fake.posts("/scroll")],
                         [("down", 300), ("up", 120)])
        self.assertEqual(self._input(type="scroll", dy=99999).status_code, 422)

    def test_navigate_opens_only_http_and_https(self):
        for good, sent in (("https://example.org/a?b=1", "https://example.org/a?b=1"),
                           ("http://localhost:3000", "http://localhost:3000"),
                           ("example.org", "https://example.org"),
                           ("example.org:8443/x", "https://example.org:8443/x")):
            self.assertEqual(self._input(type="navigate", url=good).status_code, 200, good)
            self.assertEqual(self.fake.posts("/navigate")[-1][3], {"userId": USER, "url": sent})
        sent = len(self.fake.posts("/navigate"))
        for bad in ("javascript:alert(1)", "file:///etc/passwd", "data:text/html,<p>x", "about:config",
                    "view-source:https://example.org", "/etc/passwd", "~/x", "ftp://example.org",
                    "https://", "exa mple.org", "", "example.org:99999999"):
            self.assertEqual(self._input(type="navigate", url=bad).status_code, 400, bad)
        self.assertEqual(len(self.fake.posts("/navigate")), sent)

    def test_history_verbs_and_unknown_types(self):
        for verb in ("back", "forward", "refresh"):
            self.assertEqual(self._input(type=verb).status_code, 200)
            self.assertEqual(len(self.fake.posts("/" + verb)), 1)
        for bad in ("evaluate", "close", "delete", "cookies", "viewport"):
            self.assertEqual(self._input(type=bad).status_code, 400, bad)

    def test_a_tab_camofox_does_not_know_is_a_404(self):
        self.secrets["CAMOFOX_USER_ID"] = "hermes_other"
        self.assertEqual(self.client.get(f"{PREFIX}/tabs/tab-1/frame").status_code, 404)

    def test_no_route_exposes_arbitrary_evaluation_cookies_or_closing(self):
        paths = {route.path for route in self.api.router.routes}
        self.assertEqual(paths, {"/status", "/tabs", "/tabs/{tab_id}/frame", "/tabs/{tab_id}/input"})


if __name__ == "__main__":
    unittest.main()
