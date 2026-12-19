"""Shared on-disk state for the Ares push relay.

The dashboard process writes phone registrations; the loopback relay process
reads them. Nothing here ever holds notification plaintext: the connector seals
previews with a key the relay never sees.

Layout (installation-wide, under the Hermes root, never a profile):
    <root>/plugin-data/ares-push-relay/devices.json   0600
    <root>/plugin-data/ares-push-relay/vapid.pem      0600
"""
from __future__ import annotations

import base64
import json
import os
import re
import time
from contextlib import contextmanager
from pathlib import Path

try:
    import fcntl
except ImportError:  # pragma: no cover - Windows
    fcntl = None

DATA_DIR = "ares-push-relay"
DEVICES_FILE = "devices.json"
VAPID_FILE = "vapid.pem"
MAX_DEVICES = 16

_ID_RE = re.compile(r"^[A-Za-z0-9._-]{8,128}$")
_HEX64_RE = re.compile(r"^[0-9a-f]{64}$")
_B64URL_RE = re.compile(r"^[A-Za-z0-9_-]+={0,2}$")


class StoreError(ValueError):
    """A registration that fails validation. The message names the field only."""


def hermes_root() -> Path:
    try:
        from hermes_constants import get_default_hermes_root

        return Path(get_default_hermes_root())
    except ImportError:
        return Path(os.getenv("HERMES_HOME", str(Path.home() / ".hermes")))


def data_dir(root: Path | None = None) -> Path:
    return Path(root or hermes_root()) / "plugin-data" / DATA_DIR


@contextmanager
def _locked(path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd = os.open(str(path) + ".lock", os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, "r+b") as lock:
        if fcntl is not None:
            fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def _write_private(path: Path, data: bytes) -> None:
    tmp = path.with_name(path.name + f".tmp{os.getpid()}")
    fd = os.open(tmp, os.O_CREAT | os.O_TRUNC | os.O_WRONLY, 0o600)
    with os.fdopen(fd, "wb") as out:
        out.write(data)
        out.flush()
        os.fsync(out.fileno())
    os.replace(tmp, path)
    os.chmod(path, 0o600)


def _b64url_decode(value: str) -> bytes:
    return base64.urlsafe_b64decode(value + "=" * (-len(value) % 4))


def validate_registration(device_id: str, body: dict) -> dict:
    if not isinstance(device_id, str) or not _ID_RE.match(device_id):
        raise StoreError("device_id")
    if not isinstance(body, dict):
        raise StoreError("body")
    install_id = body.get("install_id")
    if not isinstance(install_id, str) or not _HEX64_RE.match(install_id):
        raise StoreError("install_id")
    endpoint = body.get("endpoint")
    if not isinstance(endpoint, str) or not endpoint.startswith("https://") or len(endpoint) > 2048:
        raise StoreError("endpoint")
    p256dh, auth = body.get("p256dh"), body.get("auth")
    for name, value, size in (("p256dh", p256dh, 65), ("auth", auth, 16)):
        if not isinstance(value, str) or not _B64URL_RE.match(value):
            raise StoreError(name)
        try:
            if len(_b64url_decode(value)) != size:
                raise StoreError(name)
        except (ValueError, TypeError):
            raise StoreError(name) from None
    name = body.get("name") or "Ares"
    if not isinstance(name, str):
        raise StoreError("name")
    return {
        "install_id": install_id,
        "endpoint": endpoint,
        "p256dh": str(p256dh).rstrip("="),
        "auth": str(auth).rstrip("="),
        "name": name[:64],
        "registered": int(time.time()),
    }


class DeviceStore:
    def __init__(self, root: Path | None = None):
        self.dir = data_dir(root)
        self.path = self.dir / DEVICES_FILE

    def load(self) -> dict:
        try:
            raw = json.loads(self.path.read_text("utf-8"))
        except (FileNotFoundError, ValueError):
            return {}
        if not isinstance(raw, dict):
            return {}
        # Drop hand-edited or damaged entries so one bad record cannot crash every request.
        return {k: v for k, v in raw.items() if isinstance(v, dict)}

    def put(self, device_id: str, body: dict) -> dict:
        entry = validate_registration(device_id, body)
        with _locked(self.path):
            devices = self.load()
            devices[device_id] = entry
            if len(devices) > MAX_DEVICES:
                # Keep the newest registrations; a phone that re-pairs replaces itself.
                keep = sorted(devices.items(), key=lambda kv: kv[1].get("registered", 0))[-MAX_DEVICES:]
                devices = dict(keep)
            _write_private(self.path, json.dumps(devices, indent=1).encode())
        return entry

    def delete(self, device_id: str) -> bool:
        with _locked(self.path):
            devices = self.load()
            removed = devices.pop(device_id, None) is not None
            if removed:
                _write_private(self.path, json.dumps(devices, indent=1).encode())
        return removed

    def delete_if_endpoint(self, device_id: str, endpoint: str) -> bool:
        """Deletes ``device_id`` only while it still points at ``endpoint``.

        A push that failed with 404/410 names the endpoint it was sent to. If the
        phone re-registered in the meantime, its new record must survive.
        """
        with _locked(self.path):
            devices = self.load()
            current = devices.get(device_id)
            if current is None or current.get("endpoint") != endpoint:
                return False
            del devices[device_id]
            _write_private(self.path, json.dumps(devices, indent=1).encode())
        return True

    def for_install(self, install_id: str) -> list[tuple[str, dict]]:
        return [(k, v) for k, v in self.load().items() if v.get("install_id") == install_id]

    def install_ids(self) -> set[str]:
        return {v.get("install_id") for v in self.load().values()}


def vapid_path(root: Path | None = None) -> Path:
    return data_dir(root) / VAPID_FILE


def ensure_vapid(root: Path | None = None) -> Path:
    """Create the relay's VAPID P-256 key once; never rotate it (phones pin it)."""
    path = vapid_path(root)
    if path.exists():
        return path
    from cryptography.hazmat.primitives import serialization
    from cryptography.hazmat.primitives.asymmetric import ec

    with _locked(path):
        if not path.exists():
            key = ec.generate_private_key(ec.SECP256R1())
            pem = key.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,
                serialization.NoEncryption(),
            )
            _write_private(path, pem)
    return path


def vapid_public_key(root: Path | None = None) -> str:
    """Uncompressed P-256 public point, base64url without padding (the UnifiedPush/Web Push form)."""
    from cryptography.hazmat.primitives import serialization

    pem = ensure_vapid(root).read_bytes()
    key = serialization.load_pem_private_key(pem, password=None)
    raw = key.public_key().public_bytes(
        serialization.Encoding.X962, serialization.PublicFormat.UncompressedPoint
    )
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")
