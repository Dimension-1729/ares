"""Mobile-hardened ASGI wrapper around Hermes dashboard FastAPI app.

Security invariants enforced at the mobile loopback boundary:
1. Retains ONLY minimal non-sensitive ``GET /api/health`` unauthenticated.
2. Gates EVERY other HTTP path — including upstream ``PUBLIC_API_PATHS``
   (``/api/status``, ``/api/model/info``, ``/api/config/defaults``, ``/api/config/schema``,
   ``/api/dashboard/themes``, ``/api/dashboard/plugins``, ``/api/cron/fire``, ``/``) —
   behind constant-time session token verification via ``X-Hermes-Session-Token`` or
   ``Authorization: Bearer <token>``.
3. Implements ``POST /api/auth/ws-ticket`` (authenticated by header) minting single-use,
   30-second TTL WebSocket tickets so Ares's existing ``WsClient`` authenticates ``/api/ws``
   using ``Sec-WebSocket-Protocol: hermes-gateway-v1, hermes-gateway-ticket.<ticket>``
   without putting any secret token in a WebSocket URL query string.
4. Rejects query-string ``?token=`` on ``/api/ws`` and blocks desktop terminal sockets
   (``/api/pty``, ``/api/host-terminal``, ``/api/console``) pre-accept.
5. Never logs session tokens or WebSocket tickets.
"""

from __future__ import annotations

import asyncio
import hmac
import json
import secrets
import sys
import threading
import time
import urllib.parse
from typing import Any, Awaitable, Callable

GATEWAY_WS_PROTOCOL = "hermes-gateway-v1"
TICKET_PROTOCOL_PREFIX = "hermes-gateway-ticket."
BLOCKED_WS_PATHS = frozenset({"/api/pty", "/api/host-terminal", "/api/console"})

Scope = dict[str, Any]
Receive = Callable[[], Awaitable[dict[str, Any]]]
Send = Callable[[dict[str, Any]], Awaitable[None]]
AsgiApp = Callable[[Scope, Receive, Send], Awaitable[None]]


class SingleUseTicketStore:
    """Thread-safe, bounded, single-use short-lived WebSocket ticket store."""

    def __init__(self, *, ttl_seconds: float = 30.0, max_tickets: int = 64) -> None:
        self._ttl = ttl_seconds
        self._max_tickets = max_tickets
        self._lock = threading.Lock()
        self._tickets: dict[str, float] = {}

    def mint(self, *, now: float | None = None) -> str:
        ts = time.monotonic() if now is None else now
        ticket = secrets.token_urlsafe(32)
        with self._lock:
            self._prune_locked(ts)
            while len(self._tickets) >= self._max_tickets:
                oldest = next(iter(self._tickets))
                del self._tickets[oldest]
            self._tickets[ticket] = ts + self._ttl
        return ticket

    def consume(self, candidate: str, *, now: float | None = None) -> bool:
        if not candidate or len(candidate) > 256:
            return False
        ts = time.monotonic() if now is None else now
        with self._lock:
            self._prune_locked(ts)
            matched_key: str | None = None
            for key in self._tickets:
                if hmac.compare_digest(key.encode("utf-8"), candidate.encode("utf-8")):
                    matched_key = key
                    break
            if matched_key is None:
                return False
            exp = self._tickets.pop(matched_key)
            return ts <= exp

    def _prune_locked(self, now: float) -> None:
        expired = [k for k, exp in self._tickets.items() if now > exp]
        for k in expired:
            del self._tickets[k]


def _get_header(scope: Scope, name_lower: bytes) -> str:
    for raw_k, raw_v in scope.get("headers") or ():
        if raw_k.lower() == name_lower:
            return raw_v.decode("latin-1").strip()
    return ""


def _parse_ws_protocols(scope: Scope) -> tuple[list[str], str | None]:
    raw = _get_header(scope, b"sec-websocket-protocol")
    if not raw:
        return [], None
    remaining: list[str] = []
    ticket: str | None = None
    for part in raw.split(","):
        token = part.strip()
        if not token:
            continue
        if token.startswith(TICKET_PROTOCOL_PREFIX):
            val = token[len(TICKET_PROTOCOL_PREFIX) :]
            if val and ticket is None:
                ticket = val
        else:
            remaining.append(token)
    return remaining, ticket


async def _send_json_response(send: Send, status: int, payload: dict[str, Any]) -> None:
    body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    await send(
        {
            "type": "http.response.start",
            "status": status,
            "headers": [
                (b"content-type", b"application/json; charset=utf-8"),
                (b"content-length", str(len(body)).encode("ascii")),
                (b"cache-control", b"no-store"),
            ],
        }
    )
    await send({"type": "http.response.body", "body": body, "more_body": False})


class MobileHermesAsgiApp:
    """ASGI security wrapper enforcing strict loopback auth & ticket WS upgrades."""

    def __init__(
        self,
        inner: AsgiApp,
        *,
        session_token: str,
        model_ready_fn: Callable[[], bool] | None = None,
        runtime_ready_fn: Callable[[], bool] | None = None,
        active_work_fn: Callable[..., dict[str, Any]] | None = None,
        ticket_ttl_seconds: float = 30.0,
    ) -> None:
        if not session_token:
            raise ValueError("session_token must be non-empty")
        self._inner = inner
        self._session_token = session_token
        self._model_ready_fn = model_ready_fn
        self._runtime_ready_fn = runtime_ready_fn
        self._active_work_fn = active_work_fn
        self._tickets = SingleUseTicketStore(ttl_seconds=ticket_ttl_seconds)

    def _has_valid_http_auth(self, scope: Scope) -> bool:
        expected = self._session_token.encode("utf-8")
        x_tok = _get_header(scope, b"x-hermes-session-token")
        if x_tok and hmac.compare_digest(x_tok.encode("utf-8"), expected):
            return True
        auth = _get_header(scope, b"authorization")
        if auth.lower().startswith("bearer "):
            presented = auth[7:].strip()
            if presented and hmac.compare_digest(presented.encode("utf-8"), expected):
                return True
        return False

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        scope_type = scope.get("type")
        if scope_type == "lifespan":
            await self._inner(scope, receive, send)
            return

        path = str(scope.get("path") or "")
        normalized_path = path.rstrip("/") or "/"

        if scope_type == "http":
            method = str(scope.get("method") or "GET").upper()
            # Minimal non-sensitive liveness health endpoint only.
            if normalized_path == "/api/health" and method == "GET":
                model_ready = True if self._model_ready_fn is None else bool(self._model_ready_fn())
                runtime_ready = model_ready if self._runtime_ready_fn is None else bool(self._runtime_ready_fn())
                await _send_json_response(
                    send,
                    200,
                    {
                        "status": "ok" if runtime_ready else "starting",
                        "runtime_ready": runtime_ready,
                        "model_ready": model_ready,
                    },
                )
                return

            if not self._has_valid_http_auth(scope):
                await _send_json_response(send, 401, {"detail": "Unauthorized"})
                return

            if sys.platform == "ios":
                from ares_local_runtime.ios_policy import blocked_http_path
                if blocked_http_path(normalized_path):
                    await _send_json_response(send, 403, {"detail": "Disabled by bundled iOS policy"})
                    return

            # Readiness is authenticated to this exact live native incarnation;
            # public liveness alone cannot authorize binding a saved account.
            if normalized_path == "/api/local-runtime/ready" and method == "GET":
                model_ready = self._model_ready_fn is not None and bool(self._model_ready_fn())
                runtime_ready = model_ready if self._runtime_ready_fn is None else bool(self._runtime_ready_fn())
                await _send_json_response(
                    send,
                    200,
                    {
                        "status": "ok" if runtime_ready else "starting",
                        "runtime_ready": runtime_ready,
                        "model_ready": model_ready,
                    },
                )
                return

            if normalized_path == "/api/local-runtime/background-work" and method == "GET":
                # A probe failure is NOT an idle snapshot.  Dart clears its last
                # autonomous observation on non-200, avoiding a stuck-true FGS.
                probe = self._active_work_fn
                if probe is None:
                    await _send_json_response(send, 503, {"detail": "Background work probe unavailable"})
                    return
                query = urllib.parse.parse_qs(
                    (scope.get("query_string") or b"").decode("latin-1"), keep_blank_values=True
                )
                profile = (query.get("profile") or [None])[0]
                try:
                    payload = await asyncio.to_thread(probe, profile=profile)
                    if not isinstance(payload, dict) or not isinstance(payload.get("work"), list):
                        raise TypeError("invalid active-work payload")
                except Exception:
                    await _send_json_response(send, 503, {"detail": "Background work probe unavailable"})
                    return
                await _send_json_response(send, 200, payload)
                return

            if normalized_path == "/api/auth/ws-ticket" and method == "POST":
                ticket = self._tickets.mint()
                await _send_json_response(send, 200, {"ticket": ticket})
                return

            await self._inner(scope, receive, send)
            return

        if scope_type == "websocket":
            if normalized_path in BLOCKED_WS_PATHS or (sys.platform == "ios" and normalized_path != "/api/ws"):
                await send({"type": "websocket.close", "code": 4403, "reason": "disabled on mobile"})
                return

            # Explicitly forbid ?token= query-string secrets on the mobile WS surface.
            qs_raw = (scope.get("query_string") or b"").decode("latin-1")
            qs = urllib.parse.parse_qs(qs_raw, keep_blank_values=True)
            if "token" in qs or "api_key" in qs or "access_token" in qs:
                await send({"type": "websocket.close", "code": 4401, "reason": "query token disallowed"})
                return

            remaining_protocols, presented_ticket = _parse_ws_protocols(scope)
            if not presented_ticket or not self._tickets.consume(presented_ticket):
                await send({"type": "websocket.close", "code": 4401, "reason": "invalid ws ticket"})
                return

            # Forward to unmodified upstream Hermes WS handler using in-memory scope
            # credentials (never exposed on the wire or in client URLs), stripping the
            # secret ticket from sec-websocket-protocol and preserving hermes-gateway-v1.
            filtered_headers: list[tuple[bytes, bytes]] = []
            for raw_k, raw_v in scope.get("headers") or ():
                if raw_k.lower() == b"sec-websocket-protocol":
                    if remaining_protocols:
                        filtered_headers.append(
                            (b"sec-websocket-protocol", ", ".join(remaining_protocols).encode("latin-1"))
                        )
                else:
                    filtered_headers.append((raw_k, raw_v))

            forwarded_qs = dict(qs)
            forwarded_qs["token"] = [self._session_token]
            encoded_qs = urllib.parse.urlencode(forwarded_qs, doseq=True).encode("latin-1")

            forwarded_scope = dict(scope)
            forwarded_scope["headers"] = filtered_headers
            forwarded_scope["query_string"] = encoded_qs
            if remaining_protocols:
                forwarded_scope["subprotocols"] = remaining_protocols

            want_subprotocol = GATEWAY_WS_PROTOCOL if GATEWAY_WS_PROTOCOL in remaining_protocols else None

            async def _wrapped_send(message: dict[str, Any]) -> None:
                if message.get("type") == "websocket.accept" and want_subprotocol is not None:
                    if not message.get("subprotocol"):
                        patched = dict(message)
                        patched["subprotocol"] = want_subprotocol
                        await send(patched)
                        return
                await send(message)

            async def _wrapped_receive() -> dict[str, Any]:
                while True:
                    message = await receive()
                    if sys.platform != "ios" or message.get("type") != "websocket.receive":
                        return message
                    raw = message.get("text") or message.get("bytes") or ""
                    try:
                        request = json.loads(raw)
                    except (ValueError, UnicodeError):
                        return message  # upstream owns malformed JSON errors
                    from ares_local_runtime.ios_policy import ALLOWED_RPC_METHODS
                    # Batch RPCs are not part of the app contract. Responses to
                    # clarify/approval server requests have no method and pass.
                    if isinstance(request, dict) and (
                        "method" not in request or (isinstance(request["method"], str) and request["method"] in ALLOWED_RPC_METHODS)
                    ):
                        return message
                    await send({"type": "websocket.send", "text": json.dumps({
                        "jsonrpc": "2.0", "id": request.get("id") if isinstance(request, dict) else None,
                        "error": {"code": -32601, "message": "Disabled by bundled iOS policy"},
                    })})

            await self._inner(forwarded_scope, _wrapped_receive, _wrapped_send)
            return

        await self._inner(scope, receive, send)
