"""Resume ONLY an untouched, failed-start task fixture; no fence reset or bootstrap.

A real producer-schema fix may reuse its already-running isolated daemon instead
of cloning/installing another runtime. Any admitted earlier action forbids reuse.
"""

import argparse
import asyncio
import hashlib
import json
import os
from pathlib import Path
import sys
import threading
import time
import uuid
from http.server import ThreadingHTTPServer
from urllib.parse import urlparse

from native_fixture import BASE, Model, load


def run(args):
    root = args.root.resolve(strict=True)
    original = json.loads((root / "proof.json").read_text())
    assert (
        root.name.startswith("ares-native-maintenance-")
        and root.stat().st_uid == os.getuid()
    )
    assert original["root"] == str(root) and original["source_base"] == BASE
    assert (
        original["status"] == "blocked"
        and original["reason"] == "old_native_start_not_ready"
    )
    assert original["milestones"] == ["blocked_no_policy_bypass"]
    user, home = root / "user", root / "user/.hermes"
    core = home / "hermes-agent"
    assert not (home / ".ares-maintenance").exists(), (
        "An admitted action is a fence; do not reuse"
    )
    assert (home / ".env").read_text() == "ARES_SYNTHETIC_SENTINEL=unchanged\n"
    cfg = json.loads((home / "config.yaml").read_text())
    url = urlparse(cfg["model"]["base_url"])
    assert (
        cfg["model"]["provider"] == "custom" and cfg["model"]["default"] == "fake-model"
    )
    assert url.hostname == "127.0.0.1" and url.port
    peer = ThreadingHTTPServer(("127.0.0.1", url.port), Model)
    thread = threading.Thread(target=peer.serve_forever, daemon=True)
    thread.start()
    markers = {
        k: v
        for k, v in os.environ.items()
        if any(
            w in k
            for w in (
                "CONTEXT",
                "DELEGAT",
                "GUARD",
                "POLICY",
                "PERMISSION",
                "SANDBOX",
                "ISOLATION",
            )
        )
    }
    env = {
        k: os.environ[k] for k in ("PATH", "LANG", "TZ", "TMPDIR") if k in os.environ
    }
    env.update(markers)
    env.update(
        HOME=str(user),
        HERMES_HOME=str(home),
        USERPROFILE=str(user),
        PYTHONPATH=str(core),
        HERMES_DISABLE_LAZY_INSTALLS="1",
        PYTHONDONTWRITEBYTECODE="1",
    )
    os.environ.clear()
    os.environ.update(env)
    assert all(os.environ.get(k) == v for k, v in markers.items())
    runner = load(args.artifact)
    engine = runner.Maintenance(home, runner.payload())
    host = engine.factory(home, core)
    assert host.kind == "manual"
    engine.baseline()
    old_pid = host.idle()
    plan = host.cli_plan(stopping=True)
    assert (
        plan["kind"] is None
        and plan["home"] == str(home)
        and plan["core"] == str(core)
        and plan["pid"] == old_pid
    )
    report = {
        "schema": 1,
        "root": str(root),
        "status": "running",
        "proof": "real_native_manual_not_launchd",
        "source_base": BASE,
        "artifact_sha256": hashlib.sha256(args.artifact.read_bytes()).hexdigest(),
        "delegated_marker_preserved": bool(
            os.environ.get("HERMES_DELEGATED_CHILD_CONTEXT")
        ),
        "cli_target_plan": plan,
        "pids": {"old": old_pid},
        "milestones": [],
    }
    output = root / "proof-final.json"

    def mark(name):
        report["milestones"].append(name)
        output.write_text(json.dumps(report, indent=2))

    sys.path.insert(0, str(core))
    from tests.gateway.fixtures.local_recovery_probe import rpc, websocket
    from tests.gateway.test_normal_runtime_boot import control

    async def capabilities():
        deadline = time.monotonic() + 60
        while True:
            try:
                desc = control(home, "identify")
                assert desc.get("state") == "ready"
                async with websocket(home, desc) as ws:
                    result = await rpc(ws, "groups.capabilities")
                    return result["result"]
            except (
                FileNotFoundError,
                ConnectionRefusedError,
                TimeoutError,
                AssertionError,
            ):
                if time.monotonic() >= deadline:
                    raise
                await asyncio.sleep(0.2)

    protected = [
        home / "config.yaml",
        home / ".env",
        home / "history/synthetic.json",
        home / "profiles/synthetic/config.yaml",
        home / "profiles/synthetic/.env",
        core / "hermes_cli/auth.py",
    ]

    def hashes():
        return {
            str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in protected
        }

    before = hashes()
    report["protected_before"] = before
    try:
        old = asyncio.run(capabilities())
        assert "kanban_completion_handoff_v1" not in old["features"]
        report["old_capabilities"] = old
        mark("actual_750_native_idle_and_scoped_cli_target_verified_no_global_service")
        action = str(uuid.uuid4())
        engine.run("stage", action)
        applied = engine.run("apply", action)
        assert applied["state"] == "applied_awaiting_activation"
        engine.hashes("new")
        mark("actual_public_noninterrupting_stop_pid_gone_and_17_exact_new_hashes")
        engine.run("rollback", action)
        engine.hashes("old")
        restored = engine.run("activateRollback", action)
        assert (
            restored["state"] == "rolled_back_running"
            and restored["active_source"] == BASE
        )
        report["pids"]["rollback"] = restored["pid"]
        rollback_caps = asyncio.run(capabilities())
        assert "kanban_completion_handoff_v1" not in rollback_caps["features"]
        report["rollback_capabilities"] = rollback_caps
        assert engine.run("renew", action)["revision"] == "old"
        assert before == hashes()
        mark(
            "actual_rollback_old_hashes_separate_restart_old_feature_absence_and_terminal_proof"
        )
        action = str(uuid.uuid4())
        engine.run("stage", action)
        engine.run("apply", action)
        active = engine.run("activate", action)
        assert (
            active["state"] == "activated_awaiting_feature" and active["pid"] != old_pid
        )
        report["pids"]["updated"] = active["pid"]
        fixed = asyncio.run(capabilities())
        assert (
            fixed["driver"] is True
            and "kanban_completion_handoff_v1" in fixed["features"]
        )
        assert fixed["authority_gateway_id"] == old["authority_gateway_id"]
        report["new_capabilities"] = fixed
        engine.hashes("new")
        assert before == hashes()
        report["protected_after"] = hashes()
        assert engine.run("renew", action)["revision"] == "new"
        mark(
            "new_action_apply_separate_start_real_authenticated_feature_same_gateway_identity_and_preservation"
        )
        cleanup = engine.factory(home, core)
        cleanup.idle()
        cleanup.stop()
        cleanup.stopped()
        report["status"] = "passed"
        mark("actual_public_cli_cleanup_stopped_no_force_no_bootstrap")
    except Exception as error:
        report["status"] = "blocked"
        report["reason"] = (
            str(error) if isinstance(error, runner.Refused) else type(error).__name__
        )
        mark("blocked_no_retry_no_policy_bypass")
        raise
    finally:
        peer.shutdown()
        peer.server_close()
        thread.join(timeout=5)
        print(
            json.dumps(
                {
                    "proof_path": str(output),
                    "status": report["status"],
                    "milestones": report["milestones"],
                },
                indent=2,
            )
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--artifact", type=Path, required=True)
    run(parser.parse_args())
