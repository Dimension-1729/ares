"""Offline unit tests for 'Run when idle' maintenance queue and scheduler jobs.

Uses the real built embedded runner, real 750+564->3495 crypto preimages and Git
repositories, real OS flock locks, real embedded frozen operator_readiness.py,
and explicit lifecycle doubles. Explicitly NOT native launchd/systemd proof.
"""

from __future__ import annotations

import base64
import contextlib
import fcntl
import io
import json
import os
from pathlib import Path
import plistlib
import stat
import subprocess
import unittest
from unittest.mock import patch
import uuid
import zlib

import test_runner as base_tests
import test_voice_cooperation as voice_tests


class _QueueLifecycleHarness(voice_tests._VoiceLifecycleHarness):
    """Extends the Voice offline harness with scheduler job & failure hooks."""

    def __init__(self, home: Path, core: Path, runner_mod):
        super().__init__(home, core, runner_mod)
        self.installed_jobs: list[dict] = []
        self.uninstall_calls: int = 0
        self.job_installed: bool = False
        self.install_job_error: str | None = None
        self.idle_hook = None
        self.start_error: str | None = None
        self.start_leave_running: bool = False
        self.start_fail_once: bool = False

    def install_queue_job(self, runner_path, action):
        if self.install_job_error is not None:
            raise self.runner.Refused(self.install_job_error)
        self.job_installed = True
        entry = {"runner_path": str(runner_path), "action": action}
        self.installed_jobs.append(entry)
        return {"platform": "double", "label": "ai.hermes.ares-maintenance-queue"}

    def uninstall_queue_job(self):
        self.uninstall_calls += 1
        self.job_installed = False
        return {"platform": "double", "uninstalled": True}

    def idle(self):
        if self.idle_hook is not None:
            self.idle_hook()
        return super().idle()

    def start(self):
        if self.start_error is not None:
            err = self.start_error
            if self.start_fail_once:
                self.start_error = None
            if self.start_leave_running:
                self.root_state = "running"
            self.start_calls += 1
            raise self.runner.Refused(err)
        return super().start()


class MaintenanceQueueTest(unittest.TestCase):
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
        self.runner = base_tests.runner
        self.release = self.fixture.release
        self.now = 1797328800
        self.harness = _QueueLifecycleHarness(self.home, self.core, self.runner)
        self.engine = self.runner.Maintenance(
            self.home,
            self.release,
            lambda _h, _c: self.harness,
            clock=lambda: self.now,
        )
        self.fixture._write_prior_receipt(
            self.fixture.prior_action, supervisor_identity=self.harness.identity()
        )
        self.fixture.prior_snapshot = self.fixture._snapshot_tree(
            self.fixture.prior_dir
        )

    def tearDown(self):
        self.harness.close()
        self.fixture.tearDown()

    def _read_queue_json(self):
        return json.loads((self.home / ".ares-maintenance/queue/queue.json").read_text())

    def test_queue_happy_path_busy_tick_stays_queued_then_idle_tick_completes_and_uninstalls(self):
        self.harness.root_active_agents = 2
        self.harness.root_active_work_count = None  # simulates real busy+unknown-work

        inspect_before = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertEqual(inspect_before["voice_cooperation"], "busy")
        self.assertTrue(inspect_before["queue_eligible"])
        self.assertFalse(inspect_before["voice_queue_eligible"])
        self.assertIn("root_busy", inspect_before["readiness_reasons"])
        self.assertIn("root_active_work_unknown", inspect_before["readiness_reasons"])

        action = str(uuid.uuid4())
        queued = self.engine.run("queueWhenIdle", action)
        self.assertEqual(queued["state"], "queued")
        self.assertTrue(self.harness.job_installed)
        self.assertEqual(len(self.harness.installed_jobs), 1)
        self.assertEqual(self.harness.uninstall_calls, 0)

        # Verify durable queue record & copied runner hash + 0600 permissions.
        q_dir = self.home / ".ares-maintenance/queue"
        q_file = q_dir / "queue.json"
        q_runner = q_dir / "runner.py"
        self.assertEqual(stat.S_IMODE(q_file.stat().st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(q_runner.stat().st_mode), 0o600)
        q_rec = self._read_queue_json()
        self.assertEqual(q_rec["action"], action)
        self.assertEqual(q_rec["state"], "queued")
        self.assertEqual(q_rec["consent"], {"voice": False, "auto_rollback": True})
        self.assertEqual(q_rec["expires_epoch"] - q_rec["created_epoch"], 7 * 86400)
        self.assertEqual(q_rec["payload_sha256"], self.runner.PAYLOAD_SHA256)
        committed_runner_bytes = (base_tests.HERE / "embedded-runner.py").read_bytes()
        self.assertEqual(q_runner.read_bytes(), committed_runner_bytes)
        self.assertEqual(q_rec["runner_sha256"], self.runner.digest(committed_runner_bytes))

        # Busy tick: stays queued, records last_check and reason, does NOT uninstall or stop.
        self.now += 300
        tick1 = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(tick1["state"], "queued")
        self.assertEqual(tick1["reason"], "root_active_work_unknown")
        self.assertTrue(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 0)
        self.assertEqual(self.harness.stop_calls, 0)
        self.assertFalse((self.home / ".ares-maintenance" / action).exists())

        # inspect and receipt both report queued state & waiting reason.
        insp = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertEqual(insp["queue"]["state"], "queued")
        self.assertEqual(insp["queue"]["linked_action"], action)
        self.assertEqual(insp["queue"]["last_waiting_reason"], "root_active_work_unknown")
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "queued")
        self.assertEqual(rec["queue"]["state"], "queued")

        # Server becomes idle -> next tick runs stage -> apply -> activate -> done + uninstall!
        self.harness.root_active_agents = 0
        self.harness.root_active_work_count = 0
        self.now += 300
        tick2 = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(tick2["state"], "activated_awaiting_feature")
        self.assertEqual(tick2["queue"]["state"], "done")
        self.assertEqual(tick2["queue"]["outcome"], "done")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)
        self.assertEqual(self.harness.stop_calls, 1)
        self.assertEqual(self.harness.start_calls, 1)
        self.engine.hashes("new")

        # Receipt & post-done inspect both report completion cleanly.
        final_rec = self.engine.run("receipt", action)
        self.assertEqual(final_rec["state"], "activated_awaiting_feature")
        self.assertEqual(final_rec["queue"]["state"], "done")
        post_inspect = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertEqual(post_inspect["state"], "inspected")
        self.assertEqual(post_inspect["queue"]["state"], "done")
        self.assertEqual(post_inspect["queue"]["linked_state"], "activated_awaiting_feature")

        # Renew still works natively on the completed action.
        renewed = self.engine.run("renew", action)
        self.assertEqual(renewed["state"], "terminal_verified")
        self.assertEqual(renewed["revision"], "new")

    def test_queue_with_voice_happy_path_pauses_updates_restores_voice_and_uninstalls(self):
        self.harness.setup_voice(running=True)
        self.harness.root_active_agents = 1
        self.harness.root_active_work_count = 0

        insp = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertEqual(insp["voice_cooperation"], "busy")
        self.assertTrue(insp["queue_eligible"])
        self.assertTrue(insp["voice_queue_eligible"])
        self.assertTrue(insp["voice_running"])
        self.assertTrue(insp["voice_idle"])

        action = str(uuid.uuid4())
        queued = self.engine.run("queueWhenIdleWithVoice", action)
        self.assertEqual(queued["state"], "queued")
        self.assertTrue(queued["queue"]["voice"])
        self.assertEqual(self.harness.cli_invocations, [])

        # Busy tick keeps Voice untouched.
        q_runner = self.home / ".ares-maintenance/queue/runner.py"
        self.now += 300
        tick_busy = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(tick_busy["state"], "queued")
        self.assertEqual(self.harness.cli_invocations, [])
        self.assertTrue(self.harness.voice_running_flag)

        # Idle tick pauses Voice, updates Core, activates, restores Voice, uninstalls job.
        self.harness.root_active_agents = 0
        self.now += 300
        tick_done = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(tick_done["state"], "activated_awaiting_feature")
        self.assertEqual(tick_done["voice"]["state"], "restored")
        self.assertEqual(tick_done["queue"]["state"], "done")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)
        self.assertEqual(
            [inv[-4:] for inv in self.harness.cli_invocations],
            [
                ["-p", "voice", "gateway", "stop"],
                ["-p", "voice", "gateway", "start"],
            ],
        )
        self.engine.hashes("new")
        renewed = self.engine.run("renew", action)
        self.assertEqual(renewed["state"], "terminal_verified")

    def test_queue_voice_eligibility_and_without_voice_refusals(self):
        # 1. queueWhenIdleWithVoice refuses when Voice is not running.
        self.harness.root_active_agents = 1
        with self.assertRaisesRegex(self.runner.Refused, "voice_not_running"):
            self.engine.run("queueWhenIdleWithVoice", str(uuid.uuid4()))
        self.assertFalse(self.harness.job_installed)

        # 2. queueWhenIdle refuses when Voice IS running (no Voice consent).
        self.harness.setup_voice(running=True)
        with self.assertRaisesRegex(self.runner.Refused, "other_gateway_running"):
            self.engine.run("queueWhenIdle", str(uuid.uuid4()))
        self.assertFalse(self.harness.job_installed)

        # 3. queueWhenIdleWithVoice refuses when Voice itself is busy (not proven idle).
        self.harness.voice_active_agents = 1
        self.harness.setup_voice(running=True)
        insp = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertFalse(insp["queue_eligible"])
        self.assertFalse(insp["voice_queue_eligible"])
        with self.assertRaisesRegex(self.runner.Refused, "voice_busy"):
            self.engine.run("queueWhenIdleWithVoice", str(uuid.uuid4()))
        self.assertFalse(self.harness.job_installed)

    def test_queue_expiry_marks_expired_uninstalls_and_never_mutates(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        # Even if server is now idle, expiry wins!
        self.harness.root_active_agents = 0
        self.now += 7 * 86400
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_expired")
        self.assertEqual(res["queue"]["state"], "expired")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)
        self.assertEqual(self.harness.stop_calls, 0)
        self.engine.hashes("old")

    def test_cancel_queue_while_queued_succeeds_and_refuses_while_running_or_terminal(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)

        # Simulate running state -> cancelQueue MUST refuse!
        q_rec = self._read_queue_json()
        q_rec["state"] = "running"
        self.engine._write_queue_record(q_rec)
        with self.assertRaisesRegex(self.runner.Refused, "queue_running"):
            self.engine.run("cancelQueue", action)
        self.assertTrue(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 0)

        # Back to queued -> cancelQueue succeeds and uninstalls job.
        q_rec["state"] = "queued"
        self.engine._write_queue_record(q_rec)
        cancelled = self.engine.run("cancelQueue", action)
        self.assertEqual(cancelled["state"], "queue_cancelled")
        self.assertEqual(cancelled["queue"]["state"], "cancelled")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)

        # Second cancelQueue on cancelled record refuses.
        with self.assertRaisesRegex(self.runner.Refused, "queue_not_cancellable"):
            self.engine.run("cancelQueue", action)

        # After cancel, queueing a fresh action works cleanly.
        action2 = str(uuid.uuid4())
        queued2 = self.engine.run("queueWhenIdle", action2)
        self.assertEqual(queued2["state"], "queued")
        self.assertTrue(self.harness.job_installed)

    def test_transient_busy_between_readiness_and_admission_returns_to_queued(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        # Server appears idle during readiness check, then becomes busy right at host.idle()!
        self.harness.root_active_agents = 0

        def become_busy():
            self.harness.root_active_agents = 1

        self.harness.idle_hook = become_busy
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queued")
        self.assertEqual(res["reason"], "busy")
        self.assertEqual(self._read_queue_json()["state"], "queued")
        self.assertTrue(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 0)
        self.assertFalse((self.home / ".ares-maintenance" / action).exists())

    def test_gateway_restarting_keeps_the_queue_waiting_then_idle_tick_completes(self):
        # Seen live: a graceful restart reports "draining" (root_not_running)
        # for one tick, then nothing at all between processes. Both must wait,
        # not fail the queued update and remove its job.
        self.harness.root_active_agents = 2
        self.harness.root_active_work_count = None
        action = str(uuid.uuid4())
        self.assertEqual(self.engine.run("queueWhenIdle", action)["state"], "queued")
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        real_snapshot = self.harness.snapshot

        def draining():
            snap = real_snapshot()
            if snap["gateway"] is not None:
                snap["gateway"] = {**snap["gateway"], "state": "draining"}
            return snap

        self.harness.snapshot = draining
        # Idle while draining, so "not running" is the only reason: on its
        # own it used to fail the queue.
        self.harness.root_active_agents = 0
        self.harness.root_active_work_count = 0
        self.now += 60
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queued")
        self.assertEqual(res["reason"], "root_not_running")
        self.assertEqual(self._read_queue_json()["state"], "queued")

        # Between processes: no gateway is reported at all.
        self.harness.snapshot = real_snapshot
        self.harness.root_state = "stopped"
        self.now += 60
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queued")
        self.assertEqual(self._read_queue_json()["state"], "queued")
        self.assertTrue(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 0)
        self.assertFalse((self.home / ".ares-maintenance" / action).exists())

        # Back, under a new process, and idle: the update runs.
        self.harness.root_state = "running"
        self.harness.root_pid += 1
        self.harness.root_birth += 1
        self.harness.root_active_agents = 0
        self.harness.root_active_work_count = 0
        self.now += 60
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["queue"]["state"], "done", res)
        self.assertFalse(self.harness.job_installed)

    def test_hard_refusal_before_mutation_marks_failed_and_uninstalls(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        # Unrelated foreign gateway appears (not transient!) -> hard fail + uninstall.
        self.harness.root_active_agents = 0
        self.harness.extra_others.append(
            {"pid": 55555, "uid": os.getuid(), "birth": 1700009999, "parents": [1]}
        )
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_failed")
        self.assertEqual(res["queue"]["state"], "failed")
        self.assertEqual(res["reason"], "other_gateway_running")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)
        self.engine.hashes("old")

    def test_failure_after_mutation_never_retries_leaves_ledger_intact_and_uninstalls(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        # Become idle, but stop() fails during apply!
        self.harness.root_active_agents = 0
        self.harness.on_apply_stop_fail = True
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_failed")
        self.assertEqual(res["queue"]["state"], "failed")
        self.assertEqual(res["reason"], "stop_refused")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)

        # Action ledger is left intact (in 'stopping') for app recovery UI.
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "stopping")
        self.assertEqual(rec["queue"]["state"], "failed")

        # Subsequent tick NEVER retries!
        self.harness.on_apply_stop_fail = False
        stops_before = self.harness.stop_calls
        res2 = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res2["state"], "queue_failed")
        self.assertEqual(self.harness.stop_calls, stops_before)

    def test_refused_gateway_stop_returns_to_queued_and_next_tick_completes(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_dir = self.home / ".ares-maintenance/queue"
        q_runner = q_dir / "runner.py"
        action_dir = self.home / ".ares-maintenance" / action

        # Idle at the check, then the CLI's own guard refuses the stop.
        self.harness.root_active_agents = 0
        self.harness.gateway_stop_refusals = 1
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queued")
        self.assertEqual(res["reason"], "gateway_stop_refused")
        self.assertEqual(self._read_queue_json()["state"], "queued")
        self.assertTrue(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 0)
        self.assertFalse(action_dir.exists())
        self.assertEqual(self.harness.root_state, "running")
        self.engine.hashes("old")
        note = json.loads((q_dir / "last-refusal.json").read_text())
        self.assertEqual(note["args"], ["gateway", "stop"])
        self.assertIn("cron job", note["stderr"])
        self.assertEqual(stat.S_IMODE((q_dir / "last-refusal.json").stat().st_mode), 0o600)
        # The App's read sees a waiting queue, never a stuck action.
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "queued")
        self.assertNotIn("linked_state", rec["queue"])

        self.now += 300
        res2 = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res2["state"], "activated_awaiting_feature")
        self.assertEqual(self._read_queue_json()["state"], "done")
        self.engine.hashes("new")

    def test_refused_gateway_stop_with_voice_restores_voice_and_never_blocks_later_actions(self):
        self.harness.setup_voice(running=True)
        self.harness.root_active_agents = 1
        self.harness.root_active_work_count = 0
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdleWithVoice", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        self.harness.root_active_agents = 0
        self.harness.gateway_stop_refusals = 1
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_failed")
        self.assertEqual(res["reason"], "gateway_stop_refused")
        self.assertEqual(res["queue"]["linked_state"], "cancelled_voice_restored")
        self.assertEqual(res["queue"]["linked_voice"]["state"], "restored")
        self.assertEqual(self.harness.root_state, "running")
        self.assertTrue(self.harness.voice_running_flag)
        self.engine.hashes("old")
        # The finished no-op action does not block a new one.
        later = self.engine.run("inspect", str(uuid.uuid4()))
        self.assertNotIn("unfinished_prior_action", later["readiness_reasons"])

    def test_manual_apply_refused_gateway_stop_returns_to_staged_and_can_retry(self):
        action = str(uuid.uuid4())
        self.engine.run("stage", action)
        self.harness.gateway_stop_refusals = 1
        with self.assertRaisesRegex(self.runner.Refused, "gateway_stop_refused"):
            self.engine.run("apply", action)
        self.assertEqual(self.engine.run("receipt", action)["state"], "staged")
        self.engine.hashes("old")
        self.assertEqual(
            self.engine.run("apply", action)["state"], "applied_awaiting_activation"
        )

    def test_refused_gateway_stop_with_changed_gateway_stays_stopping(self):
        action = str(uuid.uuid4())
        self.engine.run("stage", action)
        self.harness.gateway_stop_refusals = 1
        real_stop = self.harness.stop

        def stop_then_new_pid():
            try:
                real_stop()
            finally:
                self.harness.root_pid += 7
                self.harness.root_birth += 7

        self.harness.stop = stop_then_new_pid
        with self.assertRaisesRegex(self.runner.Refused, "gateway_stop_refused"):
            self.engine.run("apply", action)
        self.assertEqual(self.engine.run("receipt", action)["state"], "stopping")

    def test_activation_failure_runs_consented_rollback_and_restores_564_and_voice(self):
        self.harness.setup_voice(running=True)
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdleWithVoice", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        # Become idle; first host.start() (activate) fails verification leaving gateway stopped,
        # second host.start() (activateRollback) succeeds!
        self.harness.root_active_agents = 0
        self.harness.start_error = "activation_readback_unknown"
        self.harness.start_fail_once = True
        self.harness.start_leave_running = False
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_failed")
        self.assertEqual(res["reason"], "activation_readback_unknown")
        self.assertEqual(res["queue"]["state"], "failed")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)

        # Exact 564 overlay restored (not 750) and Voice restored!
        self.engine.hashes("old")
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "rolled_back_running")
        self.assertEqual(rec["active_source"], self.runner.FILE_BASELINE_SOURCE)
        self.assertEqual(rec["voice"]["state"], "restored")
        self.assertEqual(rec["voice"]["restored_source"], self.runner.FILE_BASELINE_SOURCE)

    def test_activation_failure_with_unstopped_process_refuses_rollback_and_leaves_ledger(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        self.harness.root_active_agents = 0
        self.harness.start_error = "activation_readback_unknown"
        self.harness.start_leave_running = True
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_failed")
        self.assertEqual(res["reason"], "activation_readback_unknown")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)
        # Never overwrote files while a process was still running; ledger stays 'activating'.
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "activating")
        self.engine.hashes("new")

    def test_duplicate_queue_and_pending_action_refused(self):
        self.harness.root_active_agents = 1
        action1 = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action1)

        with self.assertRaisesRegex(self.runner.Refused, "queue_already_pending"):
            self.engine.run("queueWhenIdle", str(uuid.uuid4()))
        self.assertEqual(len(self.harness.installed_jobs), 1)
        self.assertEqual(self._read_queue_json()["action"], action1)

        # Cancel, create a staged pending action, then queueWhenIdle must refuse unfinished_prior_action.
        self.engine.run("cancelQueue", action1)
        self.harness.root_active_agents = 0
        staged_action = str(uuid.uuid4())
        self.engine.run("stage", staged_action)
        self.harness.root_active_agents = 1
        with self.assertRaisesRegex(self.runner.Refused, "unfinished_prior_action"):
            self.engine.run("queueWhenIdle", str(uuid.uuid4()))

    def test_queue_tick_not_accepted_as_ssh_or_unscheduled_operation(self):
        self.assertNotIn("queueTick", self.runner.OPERATIONS)
        action = str(uuid.uuid4())
        with self.assertRaisesRegex(self.runner.Refused, "invalid_action"):
            self.engine.run("queueTick", action)
        with self.assertRaisesRegex(self.runner.Refused, "invalid_action"):
            self.engine.run_queue_tick(action, scheduled=False)

        # main() over stdin ('-') must refuse both 2-arg and 3-arg queueTick!
        for argv in (
            ["-", "queueTick", action],
            ["-", "queueTick", action, "--scheduled"],
        ):
            buf = io.StringIO()
            with patch.object(self.runner.sys, "argv", argv), contextlib.redirect_stdout(buf):
                self.runner.main()
            out = json.loads(buf.getvalue())
            self.assertEqual(out["state"], "refused")
            self.assertEqual(out["reason"], "invalid_action")

    def test_lock_contention_is_quiet_noop(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"
        q_lock = self.home / ".ares-maintenance/queue/queue.lock"

        # Hold queue.lock externally -> quiet no-op, no state change, no uninstall.
        self.harness.root_active_agents = 0
        fd = os.open(q_lock, os.O_RDWR | os.O_CREAT, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
            self.assertEqual(res["state"], "noop_locked")
            self.assertTrue(self.harness.job_installed)
            self.assertEqual(self.harness.stop_calls, 0)
            self.assertEqual(self._read_queue_json()["state"], "queued")
        finally:
            os.close(fd)

        # Hold maintenance.lock externally -> quiet no-op.
        m_lock = self.home / ".ares-maintenance/maintenance.lock"
        fd2 = os.open(m_lock, os.O_RDWR | os.O_CREAT, 0o600)
        try:
            fcntl.flock(fd2, fcntl.LOCK_EX | fcntl.LOCK_NB)
            res2 = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
            self.assertEqual(res2["state"], "noop_locked")
            self.assertTrue(self.harness.job_installed)
            self.assertEqual(self.harness.stop_calls, 0)
        finally:
            os.close(fd2)

    def test_runner_hash_mismatch_and_symlink_in_queue_dir_refuses(self):
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdle", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        # Tamper 1 byte in queue/runner.py -> must refuse without running stage/apply/activate!
        q_runner.write_bytes(q_runner.read_bytes() + b"\n# tampered\n")
        self.harness.root_active_agents = 0
        with self.assertRaisesRegex(self.runner.Refused, "queue_runner_hash_mismatch"):
            self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(self.harness.stop_calls, 0)
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self._read_queue_json()["state"], "failed")
        self.assertEqual(self._read_queue_json()["outcome_reason"], "queue_runner_hash_mismatch")

    def test_restore_voice_failure_after_activate_leaves_ledger_intact_and_uninstalls(self):
        self.harness.setup_voice(running=True)
        self.harness.root_active_agents = 1
        action = str(uuid.uuid4())
        self.engine.run("queueWhenIdleWithVoice", action)
        q_runner = self.home / ".ares-maintenance/queue/runner.py"

        self.harness.root_active_agents = 0
        self.harness.voice_start_rc = 1
        self.now += 300
        res = self.engine.run_queue_tick(action, scheduled=True, runner_path=q_runner)
        self.assertEqual(res["state"], "queue_failed")
        self.assertEqual(res["reason"], "voice_start_refused")
        self.assertFalse(self.harness.job_installed)
        self.assertEqual(self.harness.uninstall_calls, 1)
        rec = self.engine.run("receipt", action)
        self.assertEqual(rec["state"], "restoring_voice")
        self.assertEqual(rec["voice"]["state"], "restoring")
        self.assertEqual(rec["queue"]["state"], "failed")

    def test_lifecycle_scheduler_job_install_and_uninstall_macos_launchd(self):
        user_home = self.fixture.directory
        python_bin = self.core / "venv/bin/python"
        python_bin.parent.mkdir(parents=True, exist_ok=True)
        python_bin.write_text("#!/bin/sh\n")
        python_bin.chmod(0o700)
        copied_runner = self.home / ".ares-maintenance/queue/runner.py"
        copied_runner.parent.mkdir(parents=True, exist_ok=True)
        copied_runner.write_text("# runner\n")
        copied_runner.chmod(0o600)
        action = str(uuid.uuid4())

        commands: list[list[str]] = []

        def fake_run(argv, **_kwargs):
            commands.append(list(argv))
            return subprocess.CompletedProcess(argv, 0, b"", b"")

        with (
            patch.object(self.runner.sys, "platform", "darwin"),
            patch.object(self.runner.Path, "home", return_value=user_home),
            patch.object(self.runner.subprocess, "run", side_effect=fake_run),
        ):
            host = self.runner.lifecycle(self.home, self.core)
            meta = host.install_queue_job(copied_runner, action)
            plist_path = user_home / "Library/LaunchAgents/ai.hermes.ares-maintenance-queue.plist"
            self.assertTrue(plist_path.exists())
            self.assertEqual(meta["label"], "ai.hermes.ares-maintenance-queue")
            self.assertEqual(meta["interval"], 300)
            plist = plistlib.loads(plist_path.read_bytes())
            self.assertEqual(plist["Label"], "ai.hermes.ares-maintenance-queue")
            self.assertEqual(plist["StartInterval"], 300)
            self.assertEqual(plist["RunAtLoad"], False)
            self.assertEqual(
                plist["ProgramArguments"],
                [str(python_bin), "-B", str(copied_runner), "queueTick", action, "--scheduled"],
            )
            self.assertIn(
                ["/bin/launchctl", "bootstrap", f"gui/{os.getuid()}", str(plist_path)],
                commands,
            )

            commands.clear()
            host.uninstall_queue_job()
            self.assertFalse(plist_path.exists())
            self.assertIn(
                ["/bin/launchctl", "bootout", f"gui/{os.getuid()}/ai.hermes.ares-maintenance-queue"],
                commands,
            )

    def test_darwin_self_uninstall_removes_plist_before_bootout_kills_the_tick(self):
        # The tick runs AS the queue job: real `launchctl bootout` of its own label
        # SIGTERMs the calling process. The plist must already be gone by then, or it
        # is reloaded at every login forever.
        user_home = self.fixture.directory
        python_bin = self.core / "venv/bin/python"
        python_bin.parent.mkdir(parents=True, exist_ok=True)
        python_bin.write_text("#!/bin/sh\n")
        python_bin.chmod(0o700)
        copied_runner = self.home / ".ares-maintenance/queue/runner.py"
        copied_runner.parent.mkdir(parents=True, exist_ok=True)
        copied_runner.write_text("# runner\n")
        copied_runner.chmod(0o600)
        action = str(uuid.uuid4())
        plist_path = user_home / "Library/LaunchAgents/ai.hermes.ares-maintenance-queue.plist"

        class Killed(BaseException):
            pass

        def install_run(argv, **_kwargs):
            return subprocess.CompletedProcess(argv, 0, b"", b"")

        def self_kill_run(argv, **_kwargs):
            if list(argv[:2]) == ["/bin/launchctl", "bootout"]:
                raise Killed()
            return subprocess.CompletedProcess(argv, 0, b"", b"")

        with (
            patch.object(self.runner.sys, "platform", "darwin"),
            patch.object(self.runner.Path, "home", return_value=user_home),
        ):
            with patch.object(self.runner.subprocess, "run", side_effect=install_run):
                host = self.runner.lifecycle(self.home, self.core)
                host.install_queue_job(copied_runner, action)
            self.assertTrue(plist_path.exists())
            with patch.object(self.runner.subprocess, "run", side_effect=self_kill_run):
                with self.assertRaises(Killed):
                    host.uninstall_queue_job()
            self.assertFalse(plist_path.exists())

    def test_lifecycle_scheduler_job_install_and_uninstall_linux_systemd(self):
        user_home = self.fixture.directory
        python_bin = self.core / "venv/bin/python"
        python_bin.parent.mkdir(parents=True, exist_ok=True)
        python_bin.write_text("#!/bin/sh\n")
        python_bin.chmod(0o700)
        copied_runner = self.home / ".ares-maintenance/queue/runner.py"
        copied_runner.parent.mkdir(parents=True, exist_ok=True)
        copied_runner.write_text("# runner\n")
        copied_runner.chmod(0o600)
        action = str(uuid.uuid4())

        commands: list[list[str]] = []

        def fake_run(argv, **_kwargs):
            commands.append(list(argv))
            return subprocess.CompletedProcess(argv, 0, b"", b"")

        with (
            patch.object(self.runner.sys, "platform", "linux"),
            patch.object(self.runner.Path, "home", return_value=user_home),
            patch.object(self.runner.subprocess, "run", side_effect=fake_run),
        ):
            host = self.runner.lifecycle(self.home, self.core)
            meta = host.install_queue_job(copied_runner, action)
            unit_dir = user_home / ".config/systemd/user"
            service_path = unit_dir / "ai.hermes.ares-maintenance-queue.service"
            timer_path = unit_dir / "ai.hermes.ares-maintenance-queue.timer"
            self.assertTrue(service_path.exists())
            self.assertTrue(timer_path.exists())
            self.assertEqual(meta["label"], "ai.hermes.ares-maintenance-queue")
            service_text = service_path.read_text()
            timer_text = timer_path.read_text()
            self.assertIn("Type=oneshot", service_text)
            self.assertIn(f"queueTick {action} --scheduled", service_text)
            self.assertIn("OnUnitActiveSec=300", timer_text)
            self.assertIn("Unit=ai.hermes.ares-maintenance-queue.service", timer_text)
            self.assertIn(["/usr/bin/systemctl", "--user", "daemon-reload"], commands)
            self.assertIn(
                ["/usr/bin/systemctl", "--user", "enable", "--now", "ai.hermes.ares-maintenance-queue.timer"],
                commands,
            )

            commands.clear()
            host.uninstall_queue_job()
            self.assertFalse(service_path.exists())
            self.assertFalse(timer_path.exists())
            self.assertIn(
                ["/usr/bin/systemctl", "--user", "disable", "--now", "ai.hermes.ares-maintenance-queue.timer"],
                commands,
            )
            self.assertIn(["/usr/bin/systemctl", "--user", "daemon-reload"], commands)

    def test_reuse_payload_from_refuses_tampered_payload(self):
        tampered = self.fixture.directory / "tampered-runner.py"
        bad_payload = base64.b64encode(zlib.compress(b'{"schema":2}', 9)).decode()
        tampered.write_text(
            f'PAYLOAD_B64 = {bad_payload!r}\n'
            f'PAYLOAD_SHA256 = {base_tests.builder_module.EXPECTED_PAYLOAD_SHA256!r}\n'
        )
        with self.assertRaisesRegex(ValueError, "reused_payload_sha256_mismatch"):
            base_tests.builder_module.build(
                None,
                self.fixture.directory / "out-bad",
                reuse_payload_from=tampered,
            )


if __name__ == "__main__":
    unittest.main()
