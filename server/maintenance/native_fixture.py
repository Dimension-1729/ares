#!/usr/bin/env python3
"""Real old-native daemon maintenance in an owned temporary HOME, no launchd.

Runs the FINAL embedded artifact, never a lifecycle double. Security/delegation
markers are preserved. If native policy refuses, retain a fixed blocker report;
never retry with removed markers, another verb or an alternate scheduler.
"""

import argparse
import asyncio
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re

import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"


def load(path):
    spec = importlib.util.spec_from_file_location("final_maintenance", path)
    assert spec and spec.loader
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


class Model(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        value = {
            "choices": [
                {
                    "message": {"role": "assistant", "content": "synthetic only"},
                    "finish_reason": "stop",
                }
            ]
        }
        if body.get("stream"):
            data = (
                "data: "
                + json.dumps(
                    {
                        "choices": [
                            {
                                "delta": {"content": "synthetic only"},
                                "finish_reason": "stop",
                            }
                        ]
                    }
                )
                + "\n\ndata: [DONE]\n\n"
            ).encode()
            kind = "text/event-stream"
        else:
            data, kind = json.dumps(value).encode(), "application/json"
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def prepare_native_entry(core):
    """Use a console-script entry that preserves its path in process argv."""
    entry = core / "venv/bin/hermes"
    entry.parent.mkdir(parents=True, exist_ok=True)
    entry.write_text(
        '#!/bin/sh\n'
        '\'\'\'exec\' "$(dirname -- "$0")/python" "$0" "$@"\n'
        '\' \'\'\'\n'
        'import sys\n'
        'from hermes_cli.main import main\n'
        'if __name__ == "__main__":\n'
        '    sys.exit(main())\n'
    )
    entry.chmod(0o700)
    return entry


def prepare_dashboard_dist(core):
    """Provide only the fixture page at native --skip-build's canonical path."""
    web = core / "hermes_cli/web_dist"
    web.mkdir(parents=True, exist_ok=True)
    (web / "index.html").write_text(
        "<!doctype html><title>Synthetic static page; native backend APIs are real</title>"
    )
    return web


def fixture(args):
    if getattr(args, "launchd_external", False):
        if os.environ.get('HERMES_DELEGATED_CHILD_CONTEXT') or not sys.stdin.isatty() or not sys.stdout.isatty():
            raise SystemExit('Outside human interactive Terminal required. No bootstrap/submit attempted.')
        if input('Type ISOLATED FIXTURE to create only unique task-owned launchd jobs: ') != 'ISOLATED FIXTURE':
            raise SystemExit('Not approved; no bootstrap attempted.')
    scratch = args.scratch.resolve(strict=True)
    root = Path(tempfile.mkdtemp(prefix="ares-native-maintenance-", dir=scratch))
    user, home = root / "user", root / "user/.hermes"
    core = home / "hermes-agent"
    core.mkdir(parents=True)
    archive = subprocess.Popen(
        ["git", "-C", str(args.core), "archive", BASE], stdout=subprocess.PIPE
    )
    with tarfile.open(fileobj=archive.stdout, mode="r|") as stream:
        stream.extractall(core, filter="data")
    assert archive.wait() == 0
    subprocess.run(["git", "init", "-q", str(core)], check=True)
    common = subprocess.check_output(
        ["git", "-C", str(args.core), "rev-parse", "--git-common-dir"], text=True
    ).strip()
    objects = (args.core / common).resolve() / "objects"
    (core / ".git/objects/info/alternates").write_text(str(objects) + "\n")
    subprocess.run(["git", "-C", str(core), "read-tree", BASE], check=True)
    subprocess.run(["git", "-C", str(core), "update-ref", "HEAD", BASE], check=True)
    shim = core / "venv/bin/python"
    shim.parent.mkdir(parents=True)
    import shlex

    shim.write_text("#!/bin/sh\nexec " + shlex.quote(str(args.python)) + ' "$@"\n')
    shim.chmod(0o700)
    # Own source shim, never a mutation of the reused native interpreter/runtime.
    provider = core / "hermes_cli/auth.py"
    provider.write_bytes(
        provider.read_bytes() + b"\n# unrelated synthetic provider patch\n"
    )
    peer = ThreadingHTTPServer(("127.0.0.1", 0), Model)
    thread = threading.Thread(target=peer.serve_forever, daemon=True)
    thread.start()
    defaults = (core / "hermes_cli/config_defaults.py").read_text()
    version = re.search(r"[\"\']_config_version[\"\']\s*:\s*(\d+)", defaults)
    assert version, "native config version not found"
    config = {
        "_config_version": int(version.group(1)),
        "model": {
            "provider": "custom",
            "default": "fake-model",
            "base_url": f"http://127.0.0.1:{peer.server_port}/v1",
        },
        "gateway": {"multiplex_profiles": True},
        "auxiliary": {"title_generation": {"enabled": False}},
        "platform_toolsets": {"cli": [], "desktop": []},
        "terminal": {"cwd": str(home)},
    }
    (home / "config.yaml").write_text(json.dumps(config))
    (home / ".env").write_text("ARES_SYNTHETIC_SENTINEL=unchanged\n")
    profile = home / "profiles/synthetic"
    profile.mkdir(parents=True)
    (profile / "config.yaml").write_text(json.dumps(config))
    (profile / ".env").write_text("ARES_PROFILE_SENTINEL=unchanged\n")
    (home / "history").mkdir()
    (home / "history/synthetic.json").write_text('{"fixture":"unchanged"}\n')
    for path in (home, profile):
        (path / "models_dev_cache.json").write_text(
            '{"hermes-test-offline":{"id":"hermes-test-offline","env":[],"models":{}}}'
        )
    # Preserve every inherited security/context marker, excluding credentials by
    # allowlist rather than copying the caller's provider environment.
    markers = {
        k: v
        for k, v in os.environ.items()
        if any(
            word in k
            for word in (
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
        HERMES_DISABLE_LAZY_INSTALLS="1",
        PYTHONDONTWRITEBYTECODE="1",
        PYTHONPATH=str(core),
    )
    os.environ.clear()
    os.environ.update(env)
    assert all(os.environ.get(k) == v for k, v in markers.items())
    runner = load(args.artifact)
    factory = None
    if getattr(args, "launchd_external", False):
        # ONLY an outside human may execute this branch. Definitions live in
        # the synthetic HOME, not the user's real auto-loaded LaunchAgents.
        import plistlib

        sys.path.insert(0, str(core))
        from hermes_cli.gateway_launchd import launchd_program_arguments

        entry = prepare_native_entry(core)
        prepare_dashboard_dist(core)
        agents = user / "Library/LaunchAgents"
        agents.mkdir(parents=True)
        definitions = []
        nonce = uuid.uuid4().hex
        for role in ("gateway", "dashboard"):
            label = "ai.hermes." + role + ".ares-fixture-" + nonce
            commands = (
                [str(entry), "gateway", "run", "--external-supervisor"]
                if role == "gateway"
                else [
                    str(entry),
                    "dashboard",
                    "--skip-build",
                    "--no-open",
                    "--port",
                    "0",
                ]
            )
            commands = (
                launchd_program_arguments(
                    commands, root / "gateway.stdout.log", root / "gateway.stderr.log"
                )
                if role == "gateway"
                else commands
            )
            path = agents / (label + ".plist")
            path.write_bytes(
                plistlib.dumps(
                    {
                        "Label": label,
                        "ProgramArguments": commands,
                        "KeepAlive": True,
                        "RunAtLoad": True,
                        "StandardOutPath": str(root / (role + ".stdout.log")),
                        "StandardErrorPath": str(root / (role + ".stderr.log")),
                        "EnvironmentVariables": {
                            "HOME": str(user),
                            "HERMES_HOME": str(home),
                            "PYTHONPATH": str(core),
                            "HERMES_DISABLE_LAZY_INSTALLS": "1",
                        },
                    }
                )
            )
            definitions.append((path, label))

        def factory(target_home, target_core):
            target = runner.lifecycle(target_home, target_core)
            target.kind = "launchd"
            target.services = [
                target._launchd_definition(path, label) for path, label in definitions
            ]
            return target

    engine = runner.Maintenance(
        home, runner.payload(), lifecycle_factory=factory or runner.lifecycle
    )
    host = engine.factory(home, core)
    assert host.kind == (
        "launchd" if getattr(args, "launchd_external", False) else "manual"
    )
    report = {
        "schema": 1,
        "artifact_sha256": hashlib.sha256(args.artifact.read_bytes()).hexdigest(),
        "root": str(root),
        "source_base": BASE,
        "delegated_marker_preserved": bool(
            os.environ.get("HERMES_DELEGATED_CHILD_CONTEXT")
        ),
        "proof": "real_native_launchd_unique_fixture_not_live_services"
        if getattr(args, "launchd_external", False)
        else "real_native_manual_not_launchd",
        "status": "running",
        "milestones": [],
    }
    output = root / "proof.json"

    def checkpoint(name):
        report["milestones"].append(name)
        output.write_text(json.dumps(report, indent=2))

    proc = None
    try:
        log = (root / "old-native.log").open("wb")
        if getattr(args, "launchd_external", False):
            host.cli_plan()  # Refuse any global/foreign native CLI target FIRST.
            host.start()
        else:
            proc = subprocess.Popen(
                [
                    str(shim),
                    "-B",
                    "-m",
                    "hermes_cli.main",
                    "gateway",
                    "run",
                ],
                cwd=core,
                env=env,
                stdin=subprocess.DEVNULL,
                stdout=log,
                stderr=subprocess.STDOUT,
            )
        deadline = time.monotonic() + 100
        while time.monotonic() < deadline and (proc is None or proc.poll() is None):
            try:
                old_pid = host.idle()
                break
            except Exception:
                time.sleep(0.2)
        else:
            raise RuntimeError("old_native_start_not_ready")
        checkpoint("real_old_native_running_and_idle")
        protected = [
            home / "config.yaml",
            home / ".env",
            profile / "config.yaml",
            profile / ".env",
            home / "history/synthetic.json",
            provider,
        ]
        before = {
            str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in protected
        }
        report["protected_before"] = before
        action = str(uuid.uuid4())
        staged = engine.run("stage", action)
        assert staged["pid"] == old_pid and staged["state"] == "staged"
        checkpoint("staged_final_immutable_payload")
        applied = engine.run("apply", action)
        assert applied["state"] == "applied_awaiting_activation"
        if proc is not None:
            assert proc.wait(timeout=10) == 0
        engine.hashes("new")
        checkpoint("public_native_stop_exact_process_gone_and_real_delta_applied")
        rolled = engine.run("rollback", action)
        assert rolled["state"] == "rolled_back_stopped"
        engine.hashes("old")
        old_active = engine.run("activateRollback", action)
        assert (
            old_active["state"] == "rolled_back_running"
            and old_active["active_source"] == BASE
        )
        engine.hashes("old")
        sys.path.insert(0, str(core))
        from tests.gateway.fixtures.local_recovery_probe import rpc, websocket
        from tests.gateway.test_normal_runtime_boot import control

        async def capabilities():
            deadline = time.monotonic() + 45
            while True:
                try:
                    desc = control(home, "identify")
                    assert desc.get("state") == "ready"
                    async with websocket(home, desc) as ws:
                        reply = await rpc(ws, "groups.capabilities")
                        return reply["result"]
                except (
                    FileNotFoundError,
                    ConnectionRefusedError,
                    TimeoutError,
                    AssertionError,
                ):
                    if time.monotonic() >= deadline:
                        raise
                    await asyncio.sleep(0.2)

        old_feature = asyncio.run(capabilities())
        assert "kanban_completion_handoff_v1" not in old_feature["features"]
        report["actual_rollback_capabilities"] = old_feature
        assert before == {
            str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in protected
        }
        assert engine.run("renew", action)["revision"] == "old"
        checkpoint(
            "explicit_real_rollback_restart_old_hashes_no_new_feature_and_terminal_proof"
        )
        action = str(uuid.uuid4())
        assert engine.run("stage", action)["state"] == "staged"
        assert engine.run("apply", action)["state"] == "applied_awaiting_activation"
        checkpoint("future_new_action_real_apply_after_verified_terminal_rollback")
        activated = engine.run("activate", action)
        assert (
            activated["pid"] != old_pid
            and activated["state"] == "activated_awaiting_feature"
        )
        checkpoint("separately_approved_public_native_start_new_pid")
        # Actual native authenticated websocket feature readback via the native
        # test harness's ticket flow. This test does not implement a private RPC
        # production maintenance seam.
        report["actual_capabilities"] = asyncio.run(capabilities())
        assert report["actual_capabilities"]["driver"] is True
        assert (
            "kanban_completion_handoff_v1" in report["actual_capabilities"]["features"]
        )
        engine.hashes("new")
        after = {
            str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in protected
        }
        assert before == after, "protected synthetic files changed"
        report["protected_after"] = after
        checkpoint("authenticated_native_feature_exact_new_hashes_and_preservation")
        renewed = engine.run("renew", action)
        assert renewed["state"] == "terminal_verified" and renewed["revision"] == "new"
        checkpoint("terminal_proof_allows_future_new_action_without_reapply")
        # Cleanup and rollback are both explicit fixture-owner maintenance
        # approvals, never automatic failure recovery or a live service action.
        host = engine.factory(home, core)
        host.idle()
        host.stop()
        report["rollback_proof"] = (
            "real rollback, separate old-code restart, exact old hashes and native feature absence verified"
        )
        report["status"] = "passed_manual_apply_start"
        checkpoint("native_cleanup_stopped_without_force")
    except Exception as error:
        report["status"] = "blocked"
        report["reason"] = (
            str(error)
            if isinstance(error, (runner.Refused, RuntimeError))
            else type(error).__name__
        )
        checkpoint("blocked_no_policy_bypass")
        raise
    finally:
        # Do not force-kill on a failure. Attempt only the same scoped, public,
        # noninterrupting stop if the owned daemon is provably idle.
        try:
            cleanup = engine.factory(home, core)
            if report["status"] == "blocked":
                # An admitted uncertain stop is a fence, not permission to send
                # the same physical stop again. Retain task-owned PID evidence.
                cleanup.stopped()
            else:
                cleanup.idle()
                cleanup.stop()
        except Exception:
            pass
        peer.shutdown()
        peer.server_close()
        thread.join(timeout=5)
        print(
            json.dumps(
                {
                    "proof_path": str(output),
                    "status": report["status"],
                    "reason": report.get("reason"),
                    "milestones": report["milestones"],
                },
                indent=2,
            )
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--scratch", type=Path, required=True)
    parser.add_argument("--core", type=Path, required=True)
    parser.add_argument("--python", type=Path, required=True)
    parser.add_argument("--artifact", type=Path, required=True)
    parser.add_argument(
        "--launchd-external",
        action="store_true",
        help="Outside-human-only owned unique-label fixture; never run from a supervised agent",
    )
    fixture(parser.parse_args())
