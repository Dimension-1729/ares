"""Offline unit tests for explicit consented Voice cooperation in SSH maintenance.

Uses the REAL built embedded runner, real 750+564->7ea crypto preimages and Git
repositories, real OS flock locks, real embedded frozen operator_readiness.py,
and explicit mocked public CLI invocations. Explicitly NOT native OS / live
3-service deployment proof.
"""

from __future__ import annotations

import fcntl
import json
import os
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch
import uuid

import test_runner as base_tests


class _VoiceLifecycleHarness:
    """Explicit offline lifecycle harness wrapping real Lifecycle Voice/other checks.

    Public CLI invocations (`-p voice gateway stop/start`) are mocked OFFLINE;
    NOT native OS proof.
    """

    def __init__(self, home: Path, core: Path, runner_mod):
        self.home = Path(home)
        self.core = Path(core)
        self.runner = runner_mod
        self.python = self.core / "venv/bin/python"
        self.kind = "manual"
        self.services = []
        self.admitted = []
        self.executable = {"path": str(self.python), "sha256": "harness"}
        self.root_state = "running"
        self.root_pid = 41001
        self.root_birth = 1700000100
        self.root_active_agents = 0
        self.root_active_work_count = 0
        self.root_fresh = True
        self.root_code_sha = runner_mod.CHECKOUT_BASE
        self.backends = []
        self.extra_others = []
        self.voice_running_flag = False
        self.voice_pid = 42001
        self.voice_birth = 1700000200
        self.voice_uid = os.getuid()
        self.voice_state_present = True
        self.voice_state_valid = True
        self.voice_state_str = "running"
        self.voice_fresh = True
        self.voice_code_sha = runner_mod.CHECKOUT_BASE
        self.voice_active_agents = 0
        self.voice_active_work_count = 0
        self.voice_source_matches = True
        self.voice_gateway_cmdline_matches = True
        self.voice_profile_cmdline_matches = True
        self.voice_native_owned = True
        self.voice_lock_fd = None
        self.voice_cli_kind = "launchd"
        self.voice_cli_label = "ai.hermes.gateway-voice"
        self.voice_cli_scope = f"gui/{os.getuid()}"
        self.voice_cli_path = str(
            self.home / "fake-launchagents/ai.hermes.gateway-voice.plist"
        )
        self.voice_cli_home_override = None
        self.voice_cli_core_override = None
        self.voice_cli_pid_override = None
        self.voice_cli_birth_override = None
        self.voice_stop_rc = 0
        self.voice_start_rc = 0
        self.voice_stop_leave_alive = False
        self.voice_start_next_pid = 43001
        self.voice_start_next_birth = 1700000300
        self.voice_start_reuse_old = False
        self.voice_start_bad_profile = False
        self.voice_start_bad_uid = False
        self.voice_start_stale = False
        self.voice_start_mutate_plan_before_stop = False
        self.on_voice_stopped = None
        self.on_apply_stop_fail = False
        self.cli_invocations = []
        self.cli_envs = []
        self.stop_calls = 0
        self.start_calls = 0

        # Ensure fake plist file exists and is owned.
        plist = Path(self.voice_cli_path)
        plist.parent.mkdir(parents=True, exist_ok=True)
        plist.write_text("<plist/>")

    def close(self):
        if self.voice_lock_fd is not None:
            try:
                os.close(self.voice_lock_fd)
            except OSError:
                pass
            self.voice_lock_fd = None

    def setup_voice(self, *, running=True):
        voice_home = self.home / "profiles" / "voice"
        voice_home.mkdir(parents=True, exist_ok=True)
        (voice_home / "config.yaml").write_text("voice: true\n")
        (voice_home / "profile.yaml").write_text("name: voice\n")
        self.close()
        self.voice_running_flag = running
        if running:
            self._write_voice_runtime(self.voice_pid, self.voice_birth)
        else:
            for name in ("gateway.lock", "gateway.pid", "gateway_state.json"):
                p = voice_home / name
                if p.exists():
                    p.unlink()

    def _write_voice_runtime(self, pid, birth):
        voice_home = self.home / "profiles" / "voice"
        voice_home.mkdir(parents=True, exist_ok=True)
        lock_path = voice_home / "gateway.lock"
        lock_rec = {
            "pid": pid,
            "start_time": birth,
            "kind": "hermes-gateway",
            "hermes_home": str(voice_home),
        }
        lock_path.write_text(json.dumps(lock_rec))
        fd = os.open(lock_path, os.O_RDWR | os.O_NOFOLLOW)
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        self.voice_lock_fd = fd
        pid_rec = {
            "pid": pid,
            "start_time": birth,
            "kind": "hermes-gateway",
            "hermes_home": str(voice_home),
            "argv": [str(self.core / "venv/bin/hermes"), "-p", "voice", "gateway", "run"],
        }
        (voice_home / "gateway.pid").write_text(json.dumps(pid_rec))
        state_path = voice_home / "gateway_state.json"
        if self.voice_state_present:
            state_rec = {
                "pid": pid,
                "start_time": birth,
                "hermes_home": str(voice_home),
                "gateway_state": self.voice_state_str,
                "code_sha": self.voice_code_sha,
                "active_agents": self.voice_active_agents,
                "active_work": []
                if self.voice_active_work_count == 0
                else (
                    [{"id": "w"}] * self.voice_active_work_count
                    if isinstance(self.voice_active_work_count, int)
                    and self.voice_active_work_count > 0
                    else "invalid"
                ),
            }
            state_path.write_text(json.dumps(state_rec))
        elif state_path.exists():
            state_path.unlink()

    def identity(self):
        return {
            "kind": self.kind,
            "services": self.services,
            "interpreter": self.executable,
        }

    def _check_interpreter(self):
        return None

    def _env(self):
        return dict(
            os.environ,
            HERMES_HOME=str(self.home),
            PYTHONDONTWRITEBYTECODE="1",
            PYTHONPATH=str(self.core),
        )

    def _service(self, service):
        return {"loaded": False, "running": False, "stopped": True, "pid": 0}

    def snapshot(self):
        gw = None
        if self.root_state == "running":
            gw = {
                "pid": self.root_pid,
                "uid": os.getuid(),
                "birth": self.root_birth,
                "parents": [1],
                "home_matches": True,
                "native_owned": True,
                "resume_safe": True,
                "source_matches": True,
                "state": "running",
                "code_sha": self.root_code_sha,
                "fresh": self.root_fresh,
                "updated_at": "2026-12-13T00:00:00Z",
                "active_agents": self.root_active_agents,
                "active_work_count": self.root_active_work_count,
            }
        others = list(self.extra_others)
        if self.voice_running_flag:
            others.append(
                {
                    "pid": self.voice_pid,
                    "uid": self.voice_uid,
                    "birth": self.voice_birth,
                    "parents": [1],
                }
            )
        return {"gateway": gw, "backends": list(self.backends), "others": others}

    def cli_plan(self, *, stopping=False):
        return {
            "home": str(self.home),
            "core": str(self.core),
            "kind": None,
            "path": None,
            "label": None,
            "scope": None,
            "pid": self.root_pid if self.root_state == "running" else None,
            "birth": self.root_birth if self.root_state == "running" else None,
        }

    def _native(self, code, *args, env_override=None):
        if "get_running_pid(cleanup_stale=False)" in code and env_override:
            # CLI_PLAN for voice
            v_home = self.voice_cli_home_override or str(self.home / "profiles" / "voice")
            v_core = self.voice_cli_core_override or str(self.core)
            pid = (
                self.voice_cli_pid_override
                if self.voice_cli_pid_override is not None
                else (self.voice_pid if self.voice_running_flag else None)
            )
            birth = (
                self.voice_cli_birth_override
                if self.voice_cli_birth_override is not None
                else (self.voice_birth if self.voice_running_flag else None)
            )
            return {
                "home": v_home,
                "core": v_core,
                "kind": self.voice_cli_kind,
                "path": self.voice_cli_path,
                "label": self.voice_cli_label,
                "scope": self.voice_cli_scope,
                "pid": pid,
                "birth": birth,
            }
        if "for item in json.loads(sys.argv[2]):" in code:
            # PROCESS_PROBE
            items = json.loads(args[0])
            live = []
            for item in items:
                if (
                    self.voice_running_flag
                    and item["pid"] == self.voice_pid
                    and item["birth"] == self.voice_birth
                ):
                    live.append(item["pid"])
                for extra in self.extra_others:
                    if item["pid"] == extra["pid"] and item["birth"] == extra["birth"]:
                        live.append(item["pid"])
            return live
        if "profile_cmdline_matches" in code:
            # VOICE_PROBE
            exp_pid = int(args[1])
            exp_birth = int(args[2])
            alive = (
                self.voice_running_flag
                and exp_pid == self.voice_pid
                and exp_birth == self.voice_birth
            )
            return {
                "alive": alive,
                "pid": exp_pid,
                "uid": self.voice_uid if alive else None,
                "same_uid": alive and self.voice_uid == os.getuid(),
                "birth": self.voice_birth if alive else None,
                "birth_matches": alive and self.voice_birth == exp_birth,
                "native_owned": alive and self.voice_native_owned,
                "source_matches": alive and self.voice_source_matches,
                "gateway_cmdline_matches": alive and self.voice_gateway_cmdline_matches,
                "profile_cmdline_matches": alive and self.voice_profile_cmdline_matches,
                "state_present": self.voice_state_present,
                "state_valid": self.voice_state_valid,
                "state_pid_matches": True if self.voice_state_present else None,
                "state_birth_matches": True if self.voice_state_present else None,
                "state_home_matches": True if self.voice_state_present else None,
                "state": self.voice_state_str if self.voice_state_present else None,
                "code_sha": self.voice_code_sha if self.voice_state_present else None,
                "fresh": self.voice_fresh if self.voice_state_present else None,
                "active_agents": self.voice_active_agents
                if self.voice_state_present
                else None,
                "active_work_count": self.voice_active_work_count
                if self.voice_state_present
                else None,
            }
        raise AssertionError(f"Unexpected _native probe: {code[:60]}")

    def _real_lifecycle(self):
        lc = object.__new__(self.runner.Lifecycle)
        lc.home = self.home
        lc.core = self.core
        lc.read = self.runner.read
        lc.require = self.runner.require
        lc.command = self.runner.command
        lc.owned = self.runner.owned
        lc.digest = self.runner.digest
        lc.python = self.python
        lc.executable = self.executable
        lc.kind = self.kind
        lc.services = self.services
        lc.admitted = self.admitted
        lc._check_interpreter = self._check_interpreter
        lc._env = self._env
        lc._native = self._native
        lc.snapshot = self.snapshot
        lc.cli_plan = self.cli_plan
        lc._service = self._service
        return lc

    def other_gateways(self, expected_pid, expected_birth=None, *, allowed_voice=None):
        return self._real_lifecycle().other_gateways(
            expected_pid, expected_birth, allowed_voice=allowed_voice
        )

    def idle(self):
        lc = self._real_lifecycle()
        pid = lc.idle()
        self.admitted = list(lc.admitted)
        return pid

    def running(self):
        return self._real_lifecycle().running()

    def stopped(self):
        self.runner.require(self.root_state == "stopped", "not_stopped")
        self.other_gateways(0)
        self.runner.require(self.snapshot()["others"] == [], "not_stopped")

    def stop(self):
        self.idle()
        self.stop_calls += 1
        if self.on_apply_stop_fail:
            raise self.runner.Refused("stop_refused")
        if getattr(self, "gateway_stop_refusals", 0) > 0:
            # The CLI's own busy guard said no: nothing is stopped.
            self.gateway_stop_refusals -= 1
            self.last_cli_refusal = {
                "args": ["gateway", "stop"],
                "returncode": 1,
                "stderr": "Refusing to stop: 1 cron job running",
            }
            raise self.runner.Refused("gateway_stop_refused")
        self.root_state = "stopped"

    def start(self):
        self.stopped()
        self.start_calls += 1
        self.root_state = "running"
        self.root_pid += 1
        self.root_birth += 1
        return self.root_pid

    def voice_cli_plan(self, *, stopping=False, expected_pid=None, expected_birth=None):
        return self._real_lifecycle().voice_cli_plan(
            stopping=stopping,
            expected_pid=expected_pid,
            expected_birth=expected_birth,
        )

    def voice_stopped(self, *, expected_pid=None, expected_birth=None):
        return self._real_lifecycle().voice_stopped(
            expected_pid=expected_pid, expected_birth=expected_birth
        )

    def voice_running(self, **kwargs):
        return self._real_lifecycle().voice_running(**kwargs)

    def running_with_verified_voice(self, *args, **kwargs):
        return self._real_lifecycle().running_with_verified_voice(*args, **kwargs)

    def _fake_subprocess_run(self, argv, **kwargs):
        self.cli_invocations.append(list(argv))
        self.cli_envs.append(dict(kwargs.get("env") or {}))
        if argv[-4:] == ["-p", "voice", "gateway", "stop"]:
            if self.voice_stop_rc != 0:
                return subprocess.CompletedProcess(argv, self.voice_stop_rc, b"", b"err")
            if not self.voice_stop_leave_alive:
                self.close()
                self.voice_running_flag = False
                if self.on_voice_stopped is not None:
                    self.on_voice_stopped()
            return subprocess.CompletedProcess(argv, 0, b"stopped", b"")
        if argv[-4:] == ["-p", "voice", "gateway", "start"]:
            if self.voice_start_rc != 0:
                return subprocess.CompletedProcess(argv, self.voice_start_rc, b"", b"err")
            if not self.voice_start_reuse_old:
                self.voice_pid = self.voice_start_next_pid
                self.voice_birth = self.voice_start_next_birth
                self.voice_start_next_pid += 1
                self.voice_start_next_birth += 1
            if self.voice_start_bad_profile:
                self.voice_profile_cmdline_matches = False
            if self.voice_start_bad_uid:
                self.voice_uid = os.getuid() + 1000
            if self.voice_start_stale:
                self.voice_fresh = False
            self.voice_running_flag = True
            self._write_voice_runtime(self.voice_pid, self.voice_birth)
            return subprocess.CompletedProcess(argv, 0, b"started", b"")
        raise AssertionError(f"Unexpected CLI invocation: {argv}")

    def voice_stop(self, expected_pid, expected_birth, *, expected_plan=None):
        if self.voice_start_mutate_plan_before_stop:
            self.voice_cli_pid_override = expected_pid + 999
        lc = self._real_lifecycle()
        with patch.object(self.runner.subprocess, "run", side_effect=self._fake_subprocess_run):
            with patch.object(self.runner.time, "sleep", return_value=None):
                # Shorten deadline for offline timeout tests when leave_alive=True
                if self.voice_stop_leave_alive:
                    clock = iter([0.0, 100.0, 200.0])
                    with patch.object(
                        self.runner.time, "monotonic", side_effect=lambda: next(clock, 200.0)
                    ):
                        return lc.voice_stop(
                            expected_pid, expected_birth, expected_plan=expected_plan
                        )
                return lc.voice_stop(
                    expected_pid, expected_birth, expected_plan=expected_plan
                )

    def voice_start(self, **kwargs):
        lc = self._real_lifecycle()
        with patch.object(self.runner.subprocess, "run", side_effect=self._fake_subprocess_run):
            with patch.object(self.runner.time, "sleep", return_value=None):
                if (
                    self.voice_start_reuse_old
                    or self.voice_start_bad_profile
                    or self.voice_start_bad_uid
                    or self.voice_start_stale
                ):
                    clock = iter([0.0, 1.0, 100.0, 200.0])
                    with patch.object(
                        self.runner.time, "monotonic", side_effect=lambda: next(clock, 200.0)
                    ):
                        return lc.voice_start(**kwargs)
                return lc.voice_start(**kwargs)


class ConsentedVoiceCooperationTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        base_tests.MaintenanceFilesTest.setUpClass()

    @classmethod
    def tearDownClass(cls):
        base_tests.MaintenanceFilesTest.tearDownClass()

    def setUp(self):
        self.fixture = base_tests.MaintenanceFilesTest(
            "test_payload_hash_and_path_allowlist"
        )
        self.fixture.setUp()
        self.home = self.fixture.home
        self.core = self.fixture.core
        self.release = self.fixture.release
        py = self.core / "venv/bin/python"
        py.parent.mkdir(parents=True, exist_ok=True)
        py.write_text("# synthetic interpreter, never executed\n")
        py.chmod(0o700)
        self.harness = _VoiceLifecycleHarness(self.home, self.core, base_tests.runner)
        self.addCleanup(self.harness.close)
        # Re-write prior 46 receipt bound to our harness supervisor identity.
        prior_dir = self.home / ".ares-maintenance" / base_tests.ACTUAL_PRIOR_ACTION
        if prior_dir.exists():
            import shutil

            shutil.rmtree(prior_dir)
        self.fixture._write_prior_receipt(supervisor_identity=self.harness.identity())
        self.fixture.prior_snapshot = self.fixture._snapshot_tree(prior_dir)
        self.prior_receipt_bytes = (prior_dir / "receipt.json").read_bytes()
        self.prior_manifest_disk_bytes = (prior_dir / "manifest.json").read_bytes()
        self.engine = base_tests.runner.Maintenance(
            self.home, self.release, lambda _h, _c: self.harness
        )

    def tearDown(self):
        self.harness.close()
        self.fixture.tearDown()

    def _assert_prior_46_immutable(self):
        prior_dir = self.home / ".ares-maintenance" / base_tests.ACTUAL_PRIOR_ACTION
        self.assertEqual((prior_dir / "receipt.json").read_bytes(), self.prior_receipt_bytes)
        self.assertEqual(
            (prior_dir / "manifest.json").read_bytes(), self.prior_manifest_disk_bytes
        )

    def test_no_voice_inspect_and_normal_7op_flow_unchanged(self):
        action_inspect = str(uuid.uuid4())
        info = self.engine.run("inspect", action_inspect)
        self.assertEqual(info["state"], "inspected")
        self.assertEqual(info["voice_cooperation"], "not_needed")
        self.assertFalse(info["voice_eligible"])
        self.assertFalse(info["voice_running"])
        self.assertTrue(info["root_idle"])
        self.assertFalse((self.home / ".ares-maintenance" / action_inspect).exists())
        self.assertFalse((self.home / ".ares-maintenance" / "maintenance.lock").exists())

        action = str(uuid.uuid4())
        staged = self.engine.run("stage", action)
        self.assertEqual(staged["state"], "staged")
        self.assertNotIn("voice", staged)
        applied = self.engine.run("apply", action)
        self.assertEqual(applied["state"], "applied_awaiting_activation")
        activated = self.engine.run("activate", action)
        self.assertEqual(activated["state"], "activated_awaiting_feature")
        # Previously stopped/absent Voice must NEVER start via restoreVoice.
        with self.assertRaisesRegex(base_tests.runner.Refused, "voice_not_applicable"):
            self.engine.run("restoreVoice", action)
        renewed = self.engine.run("renew", action)
        self.assertEqual(renewed["state"], "terminal_verified")
        self.assertEqual(self.harness.cli_invocations, [])
        self._assert_prior_46_immutable()

    def test_eligible_voice_consent_false_refuses_no_stop_no_writes(self):
        self.harness.setup_voice(running=True)
        inspect_id = str(uuid.uuid4())
        info = self.engine.run("inspect", inspect_id)
        self.assertEqual(info["state"], "inspected")
        self.assertEqual(info["voice_cooperation"], "available")
        self.assertTrue(info["voice_eligible"])
        self.assertTrue(info["voice_running"])
        self.assertTrue(info["voice_idle"])
        self.assertTrue(info["root_idle"])
        self.assertFalse((self.home / ".ares-maintenance" / inspect_id).exists())

        # Normal stage without Voice consent still refuses other gateway.
        stage_id = str(uuid.uuid4())
        with self.assertRaisesRegex(
            base_tests.runner.Refused, "(unknown_other_gateway|other_gateway_running)"
        ):
            self.engine.run("stage", stage_id)
        self.assertEqual(self.harness.cli_invocations, [])
        self.assertFalse((self.home / ".ares-maintenance" / stage_id).exists())
        self._assert_prior_46_immutable()

    def test_consented_voice_full_lifecycle_activate_restore_once_and_renew(self):
        self.harness.setup_voice(running=True)
        action = str(uuid.uuid4())
        with patch.dict(os.environ, {"HERMES_DELEGATED_MARKER": "preserve_me"}):
            staged = self.engine.run("stageWithVoice", action)
            self.assertEqual(staged["state"], "staged")
            self.assertEqual(staged["voice"]["state"], "paused")
            self.assertTrue(staged["voice"]["was_running"])
            self.assertEqual(staged["voice"]["original_pid"], 42001)
            self.assertEqual(len(self.harness.cli_invocations), 1)
            self.assertEqual(
                self.harness.cli_invocations[0][-4:], ["-p", "voice", "gateway", "stop"]
            )
            self.assertEqual(
                self.harness.cli_envs[0].get("HERMES_DELEGATED_MARKER"), "preserve_me"
            )

            applied = self.engine.run("apply", action)
            self.assertEqual(applied["state"], "applied_awaiting_activation")
            self.assertEqual(applied["voice"]["state"], "paused")

            # Cannot restore Voice while Core is stopped!
            with self.assertRaisesRegex(base_tests.runner.Refused, "read_receipt_no_retry"):
                self.engine.run("restoreVoice", action)
            self.assertEqual(len(self.harness.cli_invocations), 1)

            activated = self.engine.run("activate", action)
            self.assertEqual(activated["state"], "activated_awaiting_feature")
            self.assertEqual(activated["voice"]["state"], "paused")

            # Cannot retire action while originally-running Voice is still paused!
            with self.assertRaisesRegex(base_tests.runner.Refused, "voice_not_restored"):
                self.engine.run("renew", action)

            restored = self.engine.run("restoreVoice", action)
            self.assertEqual(restored["state"], "activated_awaiting_feature")
            self.assertEqual(restored["voice"]["state"], "restored")
            self.assertEqual(restored["voice"]["restored_pid"], 43001)
            self.assertEqual(
                restored["voice"]["restored_source"], base_tests.runner.SOURCE
            )
            self.assertEqual(len(self.harness.cli_invocations), 2)
            self.assertEqual(
                self.harness.cli_invocations[1][-4:],
                ["-p", "voice", "gateway", "start"],
            )
            self.assertEqual(
                self.harness.cli_envs[1].get("HERMES_DELEGATED_MARKER"), "preserve_me"
            )

            # Second restoreVoice refuses (no double-start).
            with self.assertRaisesRegex(base_tests.runner.Refused, "read_receipt_no_retry"):
                self.engine.run("restoreVoice", action)
            self.assertEqual(len(self.harness.cli_invocations), 2)

            # Renew verifies new Core + restored Voice!
            renewed = self.engine.run("renew", action)
            self.assertEqual(renewed["state"], "terminal_verified")
            self.assertEqual(renewed["revision"], "new")
            self._assert_prior_46_immutable()

    def test_prestop_refusals_do_no_stop_and_no_store_writes(self):
        cases = [
            ("voice_busy", lambda h: setattr(h, "voice_active_agents", 1), "busy"),
            ("root_busy", lambda h: setattr(h, "root_active_agents", 2), "busy"),
            (
                "voice_negative_count",
                lambda h: setattr(h, "voice_active_agents", -1),
                "unsupported",
            ),
            (
                "voice_unknown_work",
                lambda h: setattr(h, "voice_active_work_count", None),
                "unsupported",
            ),
            (
                "voice_missing_state",
                lambda h: setattr(h, "voice_state_present", False),
                "unsupported",
            ),
            (
                "voice_stale_state",
                lambda h: setattr(h, "voice_fresh", False),
                "unsupported",
            ),
            (
                "voice_wrong_source",
                lambda h: setattr(h, "voice_source_matches", False),
                "unsupported",
            ),
            (
                "voice_wrong_code_sha",
                lambda h: setattr(h, "voice_code_sha", "0" * 40),
                "unsupported",
            ),
            (
                "voice_wrong_uid",
                lambda h: setattr(h, "voice_uid", os.getuid() + 500),
                "unsupported",
            ),
            (
                "voice_wrong_cli_plan_root_label",
                lambda h: setattr(h, "voice_cli_label", "ai.hermes.gateway"),
                "unsupported",
            ),
            (
                "voice_wrong_cli_plan_home",
                lambda h: setattr(h, "voice_cli_home_override", str(self.home)),
                "unsupported",
            ),
            (
                "unknown_extra_profile",
                lambda h: h.extra_others.append(
                    {"pid": 55555, "uid": os.getuid(), "birth": 1700009999, "parents": [1]}
                ),
                "unsupported",
            ),
        ]
        for label, mutate, expected_coop in cases:
            with self.subTest(label=label):
                self.harness.close()
                self.harness = _VoiceLifecycleHarness(
                    self.home, self.core, base_tests.runner
                )
                self.harness.setup_voice(running=True)
                mutate(self.harness)
                self.harness.setup_voice(running=True)
                self.engine = base_tests.runner.Maintenance(
                    self.home, self.release, lambda _h, _c: self.harness
                )
                info = self.engine.run("inspect", str(uuid.uuid4()))
                self.assertEqual(info["voice_cooperation"], expected_coop)
                self.assertFalse(info["voice_eligible"])
                action = str(uuid.uuid4())
                with self.assertRaises(base_tests.runner.Refused):
                    self.engine.run("stageWithVoice", action)
                self.assertEqual(self.harness.cli_invocations, [])
                self.assertFalse((self.home / ".ares-maintenance" / action).exists())

    def test_producer_changes_before_stop_refuses_without_cli_stop(self):
        self.harness.setup_voice(running=True)
        self.harness.voice_start_mutate_plan_before_stop = True
        action = str(uuid.uuid4())
        with self.assertRaisesRegex(
            base_tests.runner.Refused, "voice_cli_process_changed"
        ):
            self.engine.run("stageWithVoice", action)
        self.assertEqual(self.harness.cli_invocations, [])

    def test_uncertain_stop_leaves_pausing_voice_no_autoretry_no_autostart(self):
        self.harness.setup_voice(running=True)
        self.harness.voice_stop_leave_alive = True
        action = str(uuid.uuid4())
        with self.assertRaisesRegex(
            base_tests.runner.Refused, "voice_stop_readback_unknown"
        ):
            self.engine.run("stageWithVoice", action)
        self.assertEqual(len(self.harness.cli_invocations), 1)
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "pausing_voice")
        self.assertEqual(rec["voice"]["state"], "stopping")
        # Repeating stageWithVoice returns durable receipt without repeating stop!
        again = self.engine.run("stageWithVoice", action)
        self.assertEqual(again["state"], "pausing_voice")
        self.assertEqual(len(self.harness.cli_invocations), 1)
        # restoreVoice refuses while stop is uncertain!
        with self.assertRaisesRegex(base_tests.runner.Refused, "read_receipt_no_retry"):
            self.engine.run("restoreVoice", action)
        self.assertEqual(len(self.harness.cli_invocations), 1)

    def test_stage_refused_after_clean_voice_stop_offers_explicit_restore_only(self):
        self.harness.setup_voice(running=True)
        # Root becomes busy right after Voice cleanly stops.
        self.harness.on_voice_stopped = lambda: setattr(
            self.harness, "root_active_agents", 1
        )
        action = str(uuid.uuid4())
        with self.assertRaisesRegex(base_tests.runner.Refused, "busy"):
            self.engine.run("stageWithVoice", action)
        # No automatic start occurred!
        self.assertEqual(len(self.harness.cli_invocations), 1)
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "voice_stopped_staging")
        self.assertEqual(rec["voice"]["state"], "stopped")
        # Cannot apply from voice_stopped_staging!
        with self.assertRaisesRegex(base_tests.runner.Refused, "read_receipt_no_retry"):
            self.engine.run("apply", action)
        # Explicit typed restoreVoice verifies old Core hashes and restores Voice!
        self.harness.root_active_agents = 0
        restored = self.engine.run("restoreVoice", action)
        self.assertEqual(restored["state"], "cancelled_voice_restored")
        self.assertEqual(restored["voice"]["state"], "restored")
        self.assertEqual(len(self.harness.cli_invocations), 2)

    def test_staged_cancel_restores_old_core_voice_only_and_allows_future_action(self):
        self.harness.setup_voice(running=True)
        action = str(uuid.uuid4())
        staged = self.engine.run("stageWithVoice", action)
        self.assertEqual(staged["state"], "staged")
        cancelled = self.engine.run("restoreVoice", action)
        self.assertEqual(cancelled["state"], "cancelled_voice_restored")
        self.assertEqual(
            cancelled["active_source"], base_tests.runner.FILE_BASELINE_SOURCE
        )
        self.assertEqual(cancelled["voice"]["state"], "restored")
        # Verify old 564 files untouched and renew succeeds.
        renewed = self.engine.run("renew", action)
        self.assertEqual(renewed["state"], "terminal_verified")
        self.assertEqual(renewed["revision"], "old")
        # Future inspect still works (prior 46 valid; historical cancel skipped).
        next_info = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertEqual(next_info["voice_cooperation"], "available")
        self._assert_prior_46_immutable()

    def test_apply_failure_leaves_uncertain_and_refuses_voice_restore(self):
        self.harness.setup_voice(running=True)
        action = str(uuid.uuid4())
        self.engine.run("stageWithVoice", action)
        self.harness.on_apply_stop_fail = True
        with self.assertRaisesRegex(base_tests.runner.Refused, "stop_refused"):
            self.engine.run("apply", action)
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "stopping")
        with self.assertRaisesRegex(base_tests.runner.Refused, "read_receipt_no_retry"):
            self.engine.run("restoreVoice", action)
        self.assertEqual(len(self.harness.cli_invocations), 1)

    def test_rollback_activate_rollback_then_restore_voice(self):
        self.harness.setup_voice(running=True)
        action = str(uuid.uuid4())
        self.engine.run("stageWithVoice", action)
        self.engine.run("apply", action)
        rb = self.engine.run("rollback", action)
        self.assertEqual(rb["state"], "rolled_back_stopped")
        # Voice cannot restore while old Core is still stopped!
        with self.assertRaisesRegex(base_tests.runner.Refused, "read_receipt_no_retry"):
            self.engine.run("restoreVoice", action)
        rb_run = self.engine.run("activateRollback", action)
        self.assertEqual(rb_run["state"], "rolled_back_running")
        restored = self.engine.run("restoreVoice", action)
        self.assertEqual(restored["state"], "rolled_back_running")
        self.assertEqual(restored["voice"]["state"], "restored")
        self.assertEqual(
            restored["voice"]["restored_source"], base_tests.runner.FILE_BASELINE_SOURCE
        )
        renewed = self.engine.run("renew", action)
        self.assertEqual(renewed["state"], "terminal_verified")
        self.assertEqual(renewed["revision"], "old")

    def test_previous_stopped_voice_stage_with_voice_refuses_no_start(self):
        self.harness.setup_voice(running=False)
        action = str(uuid.uuid4())
        with self.assertRaisesRegex(base_tests.runner.Refused, "voice_not_running"):
            self.engine.run("stageWithVoice", action)
        self.assertEqual(self.harness.cli_invocations, [])
        self.assertFalse((self.home / ".ares-maintenance" / action).exists())

    def test_wrong_restore_pid_or_profile_declines_without_repeat(self):
        for mode in ("reuse_old_pid", "bad_profile", "bad_uid", "stale"):
            with self.subTest(mode=mode):
                self.harness.close()
                self.harness = _VoiceLifecycleHarness(
                    self.home, self.core, base_tests.runner
                )
                self.harness.setup_voice(running=True)
                self.engine = base_tests.runner.Maintenance(
                    self.home, self.release, lambda _h, _c: self.harness
                )
                action = str(uuid.uuid4())
                self.engine.run("stageWithVoice", action)
                if mode == "reuse_old_pid":
                    self.harness.voice_start_reuse_old = True
                elif mode == "bad_profile":
                    self.harness.voice_start_bad_profile = True
                elif mode == "bad_uid":
                    self.harness.voice_start_bad_uid = True
                elif mode == "stale":
                    self.harness.voice_start_stale = True
                with self.assertRaisesRegex(
                    base_tests.runner.Refused, "voice_restore_readback_unknown"
                ):
                    self.engine.run("restoreVoice", action)
                # Start invoked at most once; receipt remains restoring_voice.
                self.assertEqual(len(self.harness.cli_invocations), 2)
                rec = self.engine.run("receipt", action)
                self.assertEqual(rec["state"], "restoring_voice")
                self.assertEqual(rec["voice"]["state"], "restoring")
                # Clean up unfinished action dir so next subTest sees clean prior 46.
                import shutil

                shutil.rmtree(self.home / ".ares-maintenance" / action)


    def _lost_voice_response(self, *, restoring=False, new_core=False):
        self.harness.setup_voice(running=True)
        action = str(uuid.uuid4())
        method = "voice_start" if restoring else "voice_stop"
        if restoring:
            self.engine.run("stageWithVoice", action)
            if new_core:
                self.engine.run("apply", action)
                self.engine.run("activate", action)
        original = getattr(self.harness, method)

        def lost(*args, **kwargs):
            original(*args, **kwargs)
            raise ConnectionError("offline loss AFTER CLI success, BEFORE receipt write")

        with patch.object(self.harness, method, side_effect=lost):
            with self.assertRaises(ConnectionError):
                self.engine.run("restoreVoice" if restoring else "stageWithVoice", action)
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "restoring_voice" if restoring else "pausing_voice")
        return action

    def test_reconcile_lost_stop_observes_only_then_distinct_explicit_cancel(self):
        action = self._lost_voice_response()
        before = list(self.harness.cli_invocations)
        rec = self.engine.run("reconcileVoice", action)
        self.assertEqual(rec["state"], "voice_stopped_staging")
        self.assertEqual(rec["voice"]["state"], "stopped")
        self.assertEqual(self.harness.cli_invocations, before)
        with self.assertRaises(base_tests.runner.Refused):
            self.engine.run("apply", action)
        rec = self.engine.run("restoreVoice", action)
        self.assertEqual(rec["state"], "cancelled_voice_restored")
        self.assertEqual(len(self.harness.cli_invocations), len(before) + 1)
        self._assert_prior_46_immutable()

    def test_reconcile_lost_restore_old_observes_only_no_second_start(self):
        action = self._lost_voice_response(restoring=True)
        before = list(self.harness.cli_invocations)
        rec = self.engine.run("reconcileVoice", action)
        self.assertEqual(rec["state"], "cancelled_voice_restored")
        self.assertEqual(rec["voice"]["restored_pid"], self.harness.voice_pid)
        self.assertEqual(self.harness.cli_invocations, before)
        with self.assertRaises(base_tests.runner.Refused):
            self.engine.run("restoreVoice", action)
        self.assertEqual(self.engine.run("renew", action)["revision"], "old")
        self._assert_prior_46_immutable()

    def test_reconcile_lost_restore_new_observes_only_and_keeps_feature_pending(self):
        action = self._lost_voice_response(restoring=True, new_core=True)
        before = list(self.harness.cli_invocations)
        rec = self.engine.run("reconcileVoice", action)
        self.assertEqual(rec["state"], "activated_awaiting_feature")
        self.assertEqual(rec["voice"]["restored_source"], base_tests.runner.SOURCE)
        self.assertEqual(self.harness.cli_invocations, before)
        self.assertEqual(self.engine.run("renew", action)["revision"], "new")
        self._assert_prior_46_immutable()

    def test_reconcile_pending_stop_refusal_matrix_preserves_intent_zero_cli(self):
        action = self._lost_voice_response()
        receipt_path = self.home / ".ares-maintenance" / action / "receipt.json"
        pristine = receipt_path.read_bytes()
        original = json.loads(pristine)
        cases = [
            ("action", lambda r: r.update(action=str(uuid.uuid4()))),
            ("uid", lambda r: r["voice"].update(original_uid=os.getuid() + 1)),
            ("pid", lambda r: r["voice"].update(original_pid=None)),
            ("birth", lambda r: r["voice"].update(original_birth=None)),
            ("profile", lambda r: r["voice"].update(profile="other")),
            ("plan", lambda r: r["voice"]["cli_plan"].update(label="other")),
            ("source", lambda r: r["binding"].update(source="0" * 40)),
            ("code", lambda r: r["voice"].update(code_sha="0" * 40)),
            ("protected", lambda r: r.update(protected={})),
        ]
        before = list(self.harness.cli_invocations)
        for label, mutate in cases:
            with self.subTest(label=label):
                rec = json.loads(pristine)
                mutate(rec)
                receipt_path.write_bytes(base_tests.runner.canonical(rec))
                pending = receipt_path.read_bytes()
                with self.assertRaises(base_tests.runner.Refused):
                    self.engine.run("reconcileVoice", action)
                self.assertEqual(receipt_path.read_bytes(), pending)
                self.assertEqual(self.harness.cli_invocations, before)
        receipt_path.write_bytes(pristine)
        for field, value in (("root_active_work_count", None),
                             ("root_active_agents", -1),
                             ("extra_others", [{"pid": 55555, "uid": os.getuid(),
                                                "birth": 1700009999, "parents": [1]}])):
            with self.subTest(field=field):
                old = getattr(self.harness, field)
                setattr(self.harness, field, value)
                with self.assertRaises(base_tests.runner.Refused):
                    self.engine.run("reconcileVoice", action)
                setattr(self.harness, field, old)
                self.assertEqual(receipt_path.read_bytes(), pristine)
        # Successful stop has not authorized arbitrary old Core drift.
        target = next(name for name, meta in self.release["files"].items() if meta["old"])
        path = self.core / target
        old_bytes = path.read_bytes()
        path.write_bytes(old_bytes + b"\n# drift\n")
        with self.assertRaises(base_tests.runner.Refused):
            self.engine.run("reconcileVoice", action)
        path.write_bytes(old_bytes)
        # Original process still alive, even with the same valid records, refuses.
        self.harness.voice_running_flag = True
        self.harness._write_voice_runtime(original["voice"]["original_pid"],
                                          original["voice"]["original_birth"])
        with self.assertRaises(base_tests.runner.Refused):
            self.engine.run("reconcileVoice", action)
        self.assertEqual(receipt_path.read_bytes(), pristine)
        self.assertEqual(self.harness.cli_invocations, before)

    def test_reconcile_pending_restore_refusal_matrix_preserves_intent_zero_cli(self):
        action = self._lost_voice_response(restoring=True)
        receipt_path = self.home / ".ares-maintenance" / action / "receipt.json"
        pristine = receipt_path.read_bytes()
        before = list(self.harness.cli_invocations)
        for field, value in (
            ("voice_uid", os.getuid() + 1000),
            ("voice_source_matches", False),
            ("voice_profile_cmdline_matches", False),
            ("voice_code_sha", "0" * 40),
            ("voice_fresh", False),
            ("voice_active_work_count", None),
            ("voice_active_agents", -1),
            ("voice_cli_pid_override", 99999),
            ("voice_cli_path", str(self.home / "wrong.plist")),
            ("voice_running_flag", False),
            ("root_active_work_count", None),
        ):
            with self.subTest(field=field):
                old = getattr(self.harness, field)
                setattr(self.harness, field, value)
                with self.assertRaises(base_tests.runner.Refused):
                    self.engine.run("reconcileVoice", action)
                setattr(self.harness, field, old)
                self.assertEqual(receipt_path.read_bytes(), pristine)
                self.assertEqual(self.harness.cli_invocations, before)
        for target in (None, "staged", "applying", "ready"):
            rec = json.loads(pristine)
            rec["voice_restore_target"] = target
            receipt_path.write_bytes(base_tests.runner.canonical(rec))
            pending = receipt_path.read_bytes()
            with self.assertRaises(base_tests.runner.Refused):
                self.engine.run("reconcileVoice", action)
            self.assertEqual(receipt_path.read_bytes(), pending)
        receipt_path.write_bytes(pristine)
        self.harness.close()
        self.harness.voice_pid = json.loads(pristine)["voice"]["original_pid"]
        self.harness.voice_birth = json.loads(pristine)["voice"]["original_birth"]
        self.harness._write_voice_runtime(self.harness.voice_pid, self.harness.voice_birth)
        with self.assertRaisesRegex(base_tests.runner.Refused, "voice_not_fresh_process"):
            self.engine.run("reconcileVoice", action)
        self.assertEqual(receipt_path.read_bytes(), pristine)
        self.assertEqual(self.harness.cli_invocations, before)


if __name__ == "__main__":
    unittest.main()
