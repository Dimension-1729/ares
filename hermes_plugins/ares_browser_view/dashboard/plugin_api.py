"""ares_browser_view — live view of the host's Camofox browser for the Ares app.

Mounted by the Hermes dashboard at ``/api/plugins/ares_browser_view/`` (behind the dashboard's own
authentication). Ares polls ``/tabs`` and ``/tabs/<id>/frame`` to draw what the agent's host browser
shows, and may send pointer/keyboard input back with ``/tabs/<id>/input`` when the user asks to
control the page.

The browser is the profile's Camofox server (``CAMOFOX_URL``; https://github.com/jo-inc/camofox-browser),
the same one the Hermes ``camofox`` plugin drives. This router is a narrow proxy:

* The client never names a Camofox ``userId``. It passes an opaque ``owner`` token from ``/tabs``; the
  server maps it to an identity derived here, so a caller cannot reach another Camofox user.
* Only http(s) navigation, and only the fixed verbs below, are forwarded.
* Nothing is stored: frames are fetched per request and not written to disk.

Camofox has no takeover lease, so input sent here can interleave with the agent's own actions. The
Ares viewer is watch-only until the user switches control on.

Standard library only (plus FastAPI, which the dashboard provides). Pillow is used to shrink frames
when it is importable; otherwise the PNG from Camofox is passed through.
"""

import asyncio
import hashlib
import io
import json
import logging
import math
import re
import struct
import urllib.error
import urllib.parse
import urllib.request
import uuid
from typing import Any, Optional

from fastapi import APIRouter, HTTPException, Query, Request
from fastapi.responses import Response
from pydantic import BaseModel, Field

log = logging.getLogger(__name__)

router = APIRouter()

API_VERSION = 1
ENGINE = "camofox"

#: Largest frame passed to a client (a full-HD PNG of a busy page is ~2 MB).
MAX_FRAME_BYTES = 12 * 1024 * 1024
#: Typed text per input call. Longer text belongs in the chat, not a remote keyboard.
MAX_TEXT_CHARS = 2000
MAX_URL_CHARS = 2048
MAX_TABS = 50
_TIMEOUT_S = 20.0

#: Keys the viewer's keyboard row may send (Playwright key names).
ALLOWED_KEYS = frozenset({
    "Enter", "Escape", "Tab", "Backspace", "Delete", "Space",
    "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight",
    "PageUp", "PageDown", "Home", "End",
})

_TAB_ID_CHARS = frozenset("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.:")


class CamofoxUnavailable(RuntimeError):
    """Camofox is not configured, not reachable, or answered an error."""

    def __init__(self, message: str, status: int = 503, upstream: Optional[int] = None):
        super().__init__(message)
        self.status = status
        #: Camofox's own HTTP status, when it answered one.
        self.upstream = upstream


# ---- Configuration (per request: the dashboard scopes the active profile) ---------------------

def _secret(name: str) -> str:
    try:
        from agent.secret_scope import get_secret
        return (get_secret(name, "") or "").strip()
    except Exception:  # noqa: BLE001 - outside Hermes (tests) there is no secret scope
        import os
        return (os.environ.get(name) or "").strip()


def _camofox_config() -> dict[str, Any]:
    try:
        from hermes_cli.config import cfg_get, read_raw_config
        block = cfg_get(read_raw_config(), "browser", "camofox", default={})
    except Exception:  # noqa: BLE001 - unreadable config: defaults
        return {}
    return block if isinstance(block, dict) else {}


def _hermes_home() -> str:
    try:
        from hermes_constants import get_hermes_home
        return str(get_hermes_home())
    except Exception:  # noqa: BLE001
        import os
        return os.path.expanduser(os.environ.get("HERMES_HOME") or "~/.hermes")


def camofox_url() -> str:
    return _secret("CAMOFOX_URL").rstrip("/")


def _auth_headers() -> dict[str, str]:
    key = _secret("CAMOFOX_API_KEY")
    return {"Authorization": f"Bearer {key}"} if key else {}


def profile_user_id() -> str:
    """The Camofox ``userId`` the Hermes camofox plugin uses for this profile.

    Derivation matches ``camofox_client.get_camofox_identity`` (uuid5 of the profile's Camofox
    state directory); an explicit ``CAMOFOX_USER_ID`` / ``browser.camofox.user_id`` wins, as there.
    """
    override = _secret("CAMOFOX_USER_ID") or str(_camofox_config().get("user_id") or "").strip()
    if override:
        return override
    scope_root = f"{_hermes_home()}/browser_auth/camofox"
    return "hermes_" + uuid.uuid5(uuid.NAMESPACE_URL, f"camofox-user:{scope_root}").hex[:10]


def owners() -> dict[str, str]:
    """``owner token -> Camofox userId`` for the active profile. Tokens are fixed words, never ids."""
    return {"profile": profile_user_id()}


def _user_for(owner: str) -> str:
    user = owners().get(owner)
    if not user:
        raise HTTPException(status_code=404, detail="unknown owner")
    return user


def _check_tab_id(tab_id: str) -> str:
    if not tab_id or len(tab_id) > 128 or not set(tab_id) <= _TAB_ID_CHARS:
        raise HTTPException(status_code=400, detail="invalid tab id")
    return tab_id


# ---- Camofox HTTP (blocking; called through asyncio.to_thread) -------------------------------

def _request(method: str, path: str, *, query: Optional[dict[str, str]] = None,
             body: Optional[dict[str, Any]] = None, raw: bool = False) -> Any:
    base = camofox_url()
    if not base:
        raise CamofoxUnavailable("Camofox is not configured on this Hermes profile (CAMOFOX_URL).", 503)
    url = base + path + ("?" + urllib.parse.urlencode(query) if query else "")
    headers = dict(_auth_headers())
    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=_TIMEOUT_S) as resp:  # noqa: S310 - operator-configured URL
            payload = resp.read(MAX_FRAME_BYTES + 1)
    except urllib.error.HTTPError as exc:
        status = 404 if exc.code == 404 else 502
        raise CamofoxUnavailable(f"Camofox answered HTTP {exc.code}.", status, exc.code) from exc
    except (urllib.error.URLError, OSError, ValueError) as exc:
        raise CamofoxUnavailable("Camofox is not reachable from Hermes.", 503) from exc
    if len(payload) > MAX_FRAME_BYTES:
        raise CamofoxUnavailable("Camofox answered more data than the viewer accepts.", 502)
    if raw:
        return payload
    try:
        return json.loads(payload.decode("utf-8")) if payload else {}
    except (UnicodeDecodeError, ValueError) as exc:
        raise CamofoxUnavailable("Camofox answered something that is not JSON.", 502) from exc


async def _camofox(method: str, path: str, **kwargs: Any) -> Any:
    try:
        return await asyncio.to_thread(_request, method, path, **kwargs)
    except CamofoxUnavailable as exc:
        raise HTTPException(status_code=exc.status, detail=str(exc)) from exc


# ---- Frames ---------------------------------------------------------------------------------

def png_size(data: bytes) -> Optional[tuple[int, int]]:
    """``(width, height)`` from a PNG header, or None when ``data`` is not a PNG."""
    if len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return None
    width, height = struct.unpack(">II", data[16:24])
    return (width, height) if width > 0 and height > 0 else None


def shrink_frame(png: bytes, max_width: int) -> tuple[bytes, str]:
    """A JPEG no wider than ``max_width`` when Pillow is available, else the PNG unchanged."""
    try:
        from PIL import Image  # type: ignore[import-not-found]
    except Exception:  # noqa: BLE001 - Pillow is optional
        return png, "image/png"
    try:
        with Image.open(io.BytesIO(png)) as image:
            image.load()
            frame = image.convert("RGB")
        if frame.width > max_width:
            frame = frame.resize((max_width, max(1, round(frame.height * max_width / frame.width))))
        out = io.BytesIO()
        frame.save(out, format="JPEG", quality=72, optimize=True)
        return out.getvalue(), "image/jpeg"
    except Exception:  # noqa: BLE001 - a frame Pillow cannot read is still a valid PNG for the client
        return png, "image/png"


# ---- Routes ---------------------------------------------------------------------------------

@router.get("/status")
async def status() -> dict[str, Any]:
    """Whether a host browser can be shown. Never raises for an absent or stopped Camofox."""
    configured = bool(camofox_url())
    reachable = False
    running = False
    if configured:
        try:
            health = await asyncio.to_thread(_request, "GET", "/health")
            reachable = True
            running = bool(isinstance(health, dict) and health.get("browserRunning"))
        except CamofoxUnavailable:
            reachable = False
    return {"api": API_VERSION, "engine": ENGINE, "configured": configured, "reachable": reachable,
            "browser_running": running, "input": True,
            "keys": sorted(ALLOWED_KEYS), "max_text": MAX_TEXT_CHARS}


@router.get("/tabs")
async def tabs() -> dict[str, Any]:
    """Open tabs of the active profile's host browser."""
    out: list[dict[str, Any]] = []
    for owner, user in owners().items():
        data = await _camofox("GET", "/tabs", query={"userId": user})
        rows = data.get("tabs") if isinstance(data, dict) else None
        for row in rows if isinstance(rows, list) else []:
            if not isinstance(row, dict):
                continue
            tab_id = str(row.get("tabId") or row.get("targetId") or "")
            if not tab_id or len(tab_id) > 128 or not set(tab_id) <= _TAB_ID_CHARS:
                continue
            out.append({"id": tab_id, "owner": owner,
                        "url": str(row.get("url") or "")[:MAX_URL_CHARS],
                        "title": str(row.get("title") or "")[:300]})
            if len(out) >= MAX_TABS:
                break
    return {"engine": ENGINE, "tabs": out}


@router.get("/tabs/{tab_id}/frame")
async def frame(tab_id: str, request: Request, owner: str = Query("profile", max_length=32),
                w: int = Query(1280, ge=240, le=1920)) -> Response:
    """The tab's current picture. ``ETag`` + ``If-None-Match`` answer 304 for an unchanged page.

    ``X-Ares-Frame-Size`` is the page's own pixel size (what ``/input`` fractions refer to).
    """
    user = _user_for(owner)
    png = await _camofox("GET", f"/tabs/{_check_tab_id(tab_id)}/screenshot", query={"userId": user}, raw=True)
    size = png_size(png)
    if size is None:
        raise HTTPException(status_code=502, detail="Camofox did not answer a picture.")
    etag = '"' + hashlib.sha256(png).hexdigest()[:32] + f'-{w}"'
    headers = {"ETag": etag, "Cache-Control": "no-store", "X-Ares-Frame-Size": f"{size[0]}x{size[1]}"}
    if request.headers.get("if-none-match") == etag:
        return Response(status_code=304, headers=headers)
    body, media_type = await asyncio.to_thread(shrink_frame, png, w)
    return Response(content=body, media_type=media_type, headers=headers)


class InputBody(BaseModel):
    """One user input. ``x``/``y`` are fractions (0..1) of the frame, so the client needs no pixel maths."""

    owner: str = Field("profile", max_length=32)
    type: str = Field(..., max_length=16)
    x: Optional[float] = Field(None, ge=0.0, le=1.0)
    y: Optional[float] = Field(None, ge=0.0, le=1.0)
    text: Optional[str] = Field(None, max_length=MAX_TEXT_CHARS)
    key: Optional[str] = Field(None, max_length=24)
    dy: Optional[int] = Field(None, ge=-4000, le=4000)
    url: Optional[str] = Field(None, max_length=MAX_URL_CHARS)


_SCHEME = re.compile(r"^[A-Za-z][A-Za-z0-9+.-]*:")
_HOST_PORT = re.compile(r"^[A-Za-z0-9.-]+:\d{1,5}(/|$)")


def normalise_url(raw: str) -> str:
    """An http(s) URL (a bare host, with or without a port, gets https), else ``""``.

    Anything that names another scheme (``javascript:``, ``file:``, ``data:``, ``about:``) is refused
    rather than turned into a host.
    """
    value = (raw or "").strip()
    if not value or any(ch.isspace() or ord(ch) < 0x20 for ch in value):
        return ""
    if value.lower().startswith(("http://", "https://")):
        pass
    elif _SCHEME.match(value) and not _HOST_PORT.match(value):
        return ""
    elif value.startswith(("/", ".", "~", "\\")):
        return ""
    else:
        value = "https://" + value
    try:
        parsed = urllib.parse.urlsplit(value)
        _ = parsed.port  # a malformed port raises here
    except ValueError:
        return ""
    if parsed.scheme.lower() not in ("http", "https") or not parsed.hostname:
        return ""
    return value


async def _viewport(tab_id: str, user: str) -> tuple[float, float]:
    """The page's CSS viewport size (what Camofox click coordinates use)."""
    data = await _camofox("POST", f"/tabs/{tab_id}/evaluate",
                          body={"userId": user, "expression": "[window.innerWidth, window.innerHeight]"})
    value = data.get("result") if isinstance(data, dict) else None
    if isinstance(value, dict):  # some builds wrap the value
        value = value.get("value")
    if (isinstance(value, list) and len(value) == 2
            and all(isinstance(v, (int, float)) and not isinstance(v, bool)
                    and math.isfinite(v) and v >= 1 for v in value)):
        return float(value[0]), float(value[1])
    raise HTTPException(status_code=502, detail="Camofox did not report the page size.")


def _point_click_expression(x: float, y: float) -> str:
    # Old Camofox only accepts element-centre selector clicks. Dispatch at the
    # actual viewport point instead; centring a canvas/body is not a point click.
    return """(() => {
      const x = %r, y = %r;
      let el = document.elementFromPoint(x, y);
      while (el && el.shadowRoot) {
        const inner = el.shadowRoot.elementFromPoint(x, y);
        if (!inner || inner === el) break;
        el = inner;
      }
      if (!el || el.localName === 'iframe' || el.localName === 'frame') return false;
      if (typeof el.focus === 'function') el.focus({preventScroll: true});
      const base = {bubbles: true, cancelable: true, composed: true,
                    view: el.ownerDocument.defaultView, clientX: x, clientY: y, button: 0};
      if (typeof PointerEvent === 'function') {
        el.dispatchEvent(new PointerEvent('pointerdown', {...base, buttons: 1,
                         pointerId: 1, pointerType: 'mouse', isPrimary: true}));
      }
      el.dispatchEvent(new MouseEvent('mousedown', {...base, buttons: 1}));
      if (typeof PointerEvent === 'function') {
        el.dispatchEvent(new PointerEvent('pointerup', {...base, buttons: 0,
                         pointerId: 1, pointerType: 'mouse', isPrimary: true}));
      }
      el.dispatchEvent(new MouseEvent('mouseup', {...base, buttons: 0}));
      el.dispatchEvent(new MouseEvent('click', {...base, buttons: 0}));
      return true;
    })()""" % (float(x), float(y))


async def _click_at(tab: str, user: str, x: float, y: float) -> None:
    """Prefer native point input; old backends retain the exact DOM event point.

    The compatibility path is not a trusted native pointer and cannot enter
    cross-origin frames. Refuse those instead of clicking the frame's centre.
    """
    try:
        await asyncio.to_thread(_request, "POST", f"/tabs/{tab}/click",
                                body={"userId": user, "coordinates": {"x": x, "y": y}})
        return
    except CamofoxUnavailable as exc:
        if exc.upstream != 400:
            raise HTTPException(status_code=exc.status, detail=str(exc)) from exc
    result = await _camofox("POST", f"/tabs/{tab}/evaluate", body={
        "userId": user, "expression": _point_click_expression(x, y)})
    if not (isinstance(result, dict) and result.get("result") is True):
        raise HTTPException(status_code=409, detail="Precise input is unavailable here; update the host Camofox backend.")


@router.post("/tabs/{tab_id}/input")
async def send_input(tab_id: str, body: InputBody) -> dict[str, Any]:
    """Forward one pointer/keyboard/navigation input to the tab."""
    user = _user_for(body.owner)
    tab = _check_tab_id(tab_id)
    kind = body.type
    if kind == "click":
        if body.x is None or body.y is None:
            raise HTTPException(status_code=400, detail="click needs x and y")
        width, height = await _viewport(tab, user)
        await _click_at(tab, user, min(width - 1, round(body.x * width, 1)),
                        min(height - 1, round(body.y * height, 1)))
    elif kind == "type":
        if not body.text:
            raise HTTPException(status_code=400, detail="type needs text")
        await _camofox("POST", f"/tabs/{tab}/type", body={"userId": user, "text": body.text, "mode": "keyboard"})
    elif kind == "press":
        if body.key not in ALLOWED_KEYS:
            raise HTTPException(status_code=400, detail="key not allowed")
        await _camofox("POST", f"/tabs/{tab}/press", body={"userId": user, "key": body.key})
    elif kind == "scroll":
        amount = body.dy if body.dy is not None else 400
        if amount == 0:
            return {"ok": True}
        await _camofox("POST", f"/tabs/{tab}/scroll", body={
            "userId": user, "direction": "down" if amount > 0 else "up", "amount": abs(amount)})
    elif kind == "navigate":
        target = normalise_url(body.url or "")
        if not target:
            raise HTTPException(status_code=400, detail="only http and https addresses can be opened")
        await _camofox("POST", f"/tabs/{tab}/navigate", body={"userId": user, "url": target})
    elif kind in ("back", "forward", "refresh"):
        await _camofox("POST", f"/tabs/{tab}/{kind}", body={"userId": user})
    else:
        raise HTTPException(status_code=400, detail="unknown input type")
    return {"ok": True}
