#!/usr/bin/env python3
"""Build the private, delta-only maintenance candidate. No network or publication.

The full-source publisher and its Google client-default audit are not modified.
"""

import argparse
import base64
import hashlib
import json
from pathlib import Path
import subprocess
import zlib

BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
TARGET = "564bda68b45727d59f9aff3aab05787b59f43994"
PATHS = (
    "gateway/hosted_room_discussion.py",
    "gateway/hosted_rooms.py",
    "gateway/kanban_watchers_notifier.py",
    "gateway/room_work/__init__.py",
    "gateway/room_work/admission.py",
    "gateway/room_work/context.py",
    "gateway/room_work/notifications.py",
    "gateway/room_work/policy.py",
    "gateway/session_group_controls.py",
    "gateway/session_hosted_service.py",
    "gateway/session_ingress.py",
    "hermes_cli/kanban_db.py",
    "hermes_cli/kanban_db_graph.py",
    "hermes_cli/kanban_db_notify.py",
    "session_rules/hosted_rooms.py",
    "tools/kanban_tools.py",
    "tui_gateway/hosted_room_service.py",
)


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def build(core, output):
    def read(ref, path):
        result = subprocess.run(
            ["git", "-C", str(core), "show", f"{ref}:{path}"], capture_output=True
        )
        return result.stdout if result.returncode == 0 else None

    files = {}
    for path in PATHS:
        old, new = read(BASE, path), read(TARGET, path)
        if new is None or old == new:
            raise ValueError("missing_or_unchanged_allowlisted_file")
        # This is a separate, intentionally conservative delta audit. Never remove
        # this check to accommodate a future baseline; review a new candidate.
        lowered = new.lower()
        if any(
            token in lowered
            for token in (b"apps.googleusercontent.com", b"gocsp-", b"google-ai-ultra")
        ):
            raise ValueError("google_client_or_provider_component_in_delta")
        files[path] = {
            "old": hashlib.sha256(old).hexdigest() if old is not None else None,
            "new": hashlib.sha256(new).hexdigest(),
            "bytes": base64.b64encode(new).decode(),
        }
    license_bytes = read(TARGET, "LICENSE")
    if license_bytes is None or not license_bytes.startswith(b"MIT License\n"):
        raise ValueError("unreviewed_license")
    manifest = {
        "schema": 1,
        "base": BASE,
        "source": TARGET,
        "feature": "kanban_completion_handoff_v1",
        "files": files,
        "license": license_bytes.decode(),
        "notice": "Delta-only Hermes Agent source. Copyright (c) 2025 Nous Research. "
        "MIT; Google credential/fork exception retained in LICENSE. "
        "No OAuth client component or credentials are included. "
        "Private review candidate; not published.",
    }
    payload = canonical(manifest)
    digest = hashlib.sha256(payload).hexdigest()
    runner = (
        Path(__file__)
        .with_name("runner.py")
        .read_text()
        .replace(
            "from lifecycle import Lifecycle",
            Path(__file__).with_name("lifecycle.py").read_text(),
        )
        .replace(
            "PAYLOAD_B64 = None",
            "PAYLOAD_B64 = "
            + repr(base64.b64encode(zlib.compress(payload, 9)).decode()),
        )
        .replace("PAYLOAD_SHA256 = None", "PAYLOAD_SHA256 = " + repr(digest))
    )
    output.mkdir(parents=True, exist_ok=False)
    (output / "manifest.json").write_bytes(payload)
    (output / "maintenance.py").write_text(runner)
    (output / "LICENSE").write_bytes(license_bytes)
    (output / "NOTICE").write_text(manifest["notice"] + "\n")
    result = {
        "payload_sha256": digest,
        "runner_sha256": hashlib.sha256(runner.encode()).hexdigest(),
        "base": BASE,
        "source": TARGET,
        "files": len(files),
        "published": False,
    }
    (output / "receipt.json").write_bytes(canonical(result))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--core", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    build(args.core, args.output)
