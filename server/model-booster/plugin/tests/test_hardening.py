"""Regressions for review findings 9-13 and settings validation (FakeWriter, no hermes CLI)."""
import json
import unittest
from datetime import timedelta

import yaml

from model_booster import core, runtime
from tests.helpers import BASE_MODEL, CODEX_MODEL, KIMI_MODEL, RULES, T0, payload, read_cfg
from tests.test_review_extra import Base, FakeWriter

H = timedelta(hours=1)
M = timedelta(minutes=1)


class ResetJump(unittest.TestCase):
    """Finding 9: a later reset time alone is not proof of a reset; a refill is."""

    def active(self, remaining_at_start=60.0):
        r = core.parse_rules(RULES)[0]
        return r, {"rule_id": r.id, "window_key": r.window_key,
                   "reset_at": (T0 + 5 * H).isoformat(), "applied_model": r.model,
                   "model_name": r.model_name, "effort": "high",
                   "remaining_at_start": remaining_at_start}

    def test_coarse_text_drift_is_not_a_reset(self):
        rules = core.parse_rules(RULES)
        _, act = self.active()
        snap = core.parse_quota_payload(payload(T0, codex=(40, T0 + 6 * H + 30 * M)))
        self.assertEqual(core.end_reason(act, rules, snap, core.DEFAULT_SETTINGS, T0), "")

    def test_refilled_window_is_a_reset(self):
        rules = core.parse_rules(RULES)
        _, act = self.active()
        snap = core.parse_quota_payload(payload(T0, codex=(100, T0 + 7 * 24 * H)))
        self.assertEqual(core.end_reason(act, rules, snap, core.DEFAULT_SETTINGS, T0), "window reset")


class ResetParsing(unittest.TestCase):
    """Finding 10."""

    def test_case_and_spacing(self):
        for text in ("Resets in 2h 30m", "resets in 2 h 30 min", "RESETS IN 2 hours 30 minutes"):
            self.assertEqual(core.parse_reset(text, T0), T0 + 2 * H + 30 * M, text)

    def test_months_are_not_minutes(self):
        self.assertIsNone(core.parse_reset("resets in 1mo", T0))


class Races(Base):
    def test_pause_landing_mid_tick_blocks_start(self):
        """Finding 11: a pause written after the tick read control.json still wins."""
        orig = runtime.is_paused
        calls = {"n": 0}

        def flipping(home=None):
            calls["n"] += 1
            return calls["n"] > 1  # not paused at the top of the tick, paused at apply time

        runtime.is_paused = flipping
        try:
            self.tick(T0, codex=(50, T0 + 5 * H))
        finally:
            runtime.is_paused = orig
        self.assertEqual(read_cfg(self.home)["model"], BASE_MODEL)
        self.assertIsNone(json.loads((runtime.data_dir(self.home) / "state.json").read_text()).get("active"))

    def test_hand_edit_during_tick_is_not_overwritten(self):
        """Finding 12: config changed between the read and the write aborts the start."""
        orig = FakeWriter.set_model
        home = self.home

        def edit_then_write(self_, model):
            if not getattr(edit_then_write, "done", False):
                edit_then_write.done = True
                cfg = yaml.safe_load((home / "config.yaml").read_text())
                cfg["model"] = dict(KIMI_MODEL)
                (home / "config.yaml").write_text(yaml.safe_dump(cfg))
            return orig(self_, model)

        # The edit must land after the tick's read; simulate it inside the start path's re-read.
        real_read = runtime.read_config
        state = {"n": 0}

        def read_then_edit(h):
            state["n"] += 1
            cfg = real_read(h)
            if state["n"] == 1:  # the tick's first read sees the baseline; then the user edits
                c2 = dict(cfg)
                c2["model"] = dict(KIMI_MODEL)
                (h / "config.yaml").write_text(yaml.safe_dump(c2))
            return cfg

        runtime.read_config = read_then_edit
        try:
            st = self.tick(T0, codex=(50, T0 + 5 * H))
        finally:
            runtime.read_config = real_read
        self.assertEqual(read_cfg(self.home)["model"], KIMI_MODEL)
        self.assertIn("changed", st["error"])
        self.assertIsNone(json.loads((runtime.data_dir(self.home) / "state.json").read_text()).get("active"))


class CorruptState(Base):
    """Finding 13: a malformed active record restores the baseline instead of crashing forever."""

    def test_missing_keys_restore_baseline(self):
        self.tick(T0, codex=(50, T0 + 5 * H))
        self.assertEqual(read_cfg(self.home)["model"], CODEX_MODEL)
        sp = runtime.data_dir(self.home) / "state.json"
        st = json.loads(sp.read_text())
        del st["active"]["reset_at"]
        sp.write_text(json.dumps(st))
        out = self.tick(T0 + 5 * M, codex=(50, T0 + 5 * H))
        self.assertIn("state", out["error"])
        self.assertEqual(read_cfg(self.home)["model"], BASE_MODEL)
        self.assertNotIn("gpt-6.1-sol-900k", read_cfg(self.home)["agent"].get("reasoning_overrides") or {})

    def test_garbage_state_file_never_crashes(self):
        (runtime.data_dir(self.home) / "state.json").write_text(json.dumps({"active": "x", "skip": 3}))
        out = self.tick(T0, codex=(50, T0 + 5 * H))
        self.assertIn("state", out["error"])
        self.assertEqual(read_cfg(self.home)["model"], BASE_MODEL)


class SettingsValidation(Base):
    def test_non_numeric_setting_fails_safe(self):
        self.tick(T0, codex=(50, T0 + 5 * H))
        sp = runtime.data_dir(self.home) / "settings.json"
        s = json.loads(sp.read_text())
        s["settings"]["horizon_hours"] = "24"
        sp.write_text(json.dumps(s))
        out = self.tick(T0 + 5 * M, codex=(50, T0 + 5 * H))
        self.assertIn("settings", out["error"])
        self.assertEqual(read_cfg(self.home)["model"], BASE_MODEL)

    def test_unknown_effort_is_refused(self):
        sp = runtime.data_dir(self.home) / "settings.json"
        s = json.loads(sp.read_text())
        s["rules"][0]["effort"] = "turbo"
        sp.write_text(json.dumps(s))
        out = self.tick(T0, codex=(50, T0 + 5 * H))
        self.assertIn("settings", out["error"])
        self.assertEqual(read_cfg(self.home)["model"], BASE_MODEL)


if __name__ == "__main__":
    unittest.main()
