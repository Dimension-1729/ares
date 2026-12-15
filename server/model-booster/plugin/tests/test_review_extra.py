"""Extra review tests. A fake in-process writer stands in for the hermes CLI."""
import json
import tempfile
import unittest
from datetime import timedelta
from pathlib import Path

import yaml

from model_booster import core, runtime
from tests.helpers import BASE_MODEL, CODEX_MODEL, KIMI_MODEL, T0, make_home, payload, read_cfg, write_usage

H = timedelta(hours=1)
M = timedelta(minutes=1)


class FakeWriter:
    """Writes config.yaml directly. fail_model / fail_overrides: raise BEFORE or AFTER writing."""
    fail_model = None        # None | "before" | "after"
    fail_overrides = None
    crash_after_model = False

    def __init__(self, home, hermes_bin):
        self.home = home

    def _edit(self, fn):
        p = self.home / "config.yaml"
        cfg = yaml.safe_load(p.read_text()) or {}
        fn(cfg)
        p.write_text(yaml.safe_dump(cfg, sort_keys=False))

    def set_model(self, model):
        if FakeWriter.fail_model == "before":
            raise RuntimeError("simulated failure before write")
        self._edit(lambda c: c.__setitem__("model", model))
        if FakeWriter.crash_after_model:
            raise SystemExit("simulated crash after model write")
        if FakeWriter.fail_model == "after":
            raise RuntimeError("simulated failure after write")

    def set_overrides(self, ro):
        if FakeWriter.fail_overrides == "before":
            raise RuntimeError("simulated overrides failure")
        self._edit(lambda c: c.setdefault("agent", {}).__setitem__("reasoning_overrides", ro))


class Base(unittest.TestCase):
    def setUp(self):
        FakeWriter.fail_model = FakeWriter.fail_overrides = None
        FakeWriter.crash_after_model = False
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.home = make_home(self.root)

    def tearDown(self):
        self.tmp.cleanup()

    def tick(self, now, **usage):
        write_usage(self.root, payload(now, **usage))
        return runtime.tick(now=now, home=self.home, writer_factory=FakeWriter)

    def state(self):
        return json.loads((runtime.data_dir(self.home) / "state.json").read_text())


class CrashSafety(Base):
    def test_crash_after_model_write_still_reverts_to_real_baseline(self):
        FakeWriter.crash_after_model = True
        with self.assertRaises(SystemExit):
            self.tick(T0, codex=(50, T0 + 5 * H))
        FakeWriter.crash_after_model = False
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], CODEX_MODEL))
        self.tick(T0 + 5 * M, codex=(50, T0 + 5 * H))
        self.tick(T0 + 5 * H + M, codex=(100, T0 + 7 * 24 * H))
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], BASE_MODEL),
                        read_cfg(self.home)["model"])

    def test_failed_switch_write_does_not_turn_into_abandon(self):
        self.tick(T0, codex=(50, T0 + 5 * H), kimi=(70, T0 + 20 * H))
        FakeWriter.fail_model = "before"
        self.tick(T0 + 5 * M, codex=(0, T0 + 5 * H), kimi=(70, T0 + 20 * H))
        FakeWriter.fail_model = None
        self.tick(T0 + 10 * M, codex=(0, T0 + 5 * H), kimi=(70, T0 + 20 * H))
        self.tick(T0 + 20 * H + M, codex=(100, T0 + 7 * 24 * H), kimi=(100, T0 + 30 * 24 * H))
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], BASE_MODEL),
                        read_cfg(self.home)["model"])

    def test_readback_mismatch_after_write_keeps_baseline(self):
        FakeWriter.fail_model = "after"   # written, but the writer reports failure
        self.tick(T0, codex=(50, T0 + 5 * H))
        FakeWriter.fail_model = None
        self.assertIsNotNone(self.state().get("baseline"))
        self.tick(T0 + 5 * H + M, codex=(100, T0 + 7 * 24 * H))
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], BASE_MODEL))


class ConfigUnreadable(Base):
    def test_unreadable_config_never_starts_and_never_writes_null(self):
        (self.home / "config.yaml").write_text("model: [unterminated\n")
        st = self.tick(T0, codex=(50, T0 + 5 * H))
        self.assertIsNone(self.state().get("active"))
        self.assertIn("config", st["error"])

    def test_unreadable_config_does_not_abandon_active_boost(self):
        self.tick(T0, codex=(50, T0 + 5 * H))
        good = (self.home / "config.yaml").read_text()
        (self.home / "config.yaml").write_text("model: [unterminated\n")
        self.tick(T0 + 5 * M, codex=(50, T0 + 5 * H))
        self.assertIsNotNone(self.state().get("active"))
        (self.home / "config.yaml").write_text(good)
        self.tick(T0 + 5 * H + M, codex=(100, T0 + 7 * 24 * H))
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], BASE_MODEL))


class UserChoices(Base):
    def test_observe_mode_does_not_overwrite_hand_changed_model(self):
        self.tick(T0, codex=(50, T0 + 5 * H))
        cfg = read_cfg(self.home)
        cfg["model"] = dict(KIMI_MODEL)
        (self.home / "config.yaml").write_text(yaml.safe_dump(cfg))
        sp = runtime.data_dir(self.home) / "settings.json"
        s = json.loads(sp.read_text())
        s["settings"]["mode"] = "observe"
        sp.write_text(json.dumps(s))
        self.tick(T0 + 5 * M, codex=(50, T0 + 5 * H))
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], KIMI_MODEL))

    def test_revert_keeps_other_overrides_added_during_boost(self):
        self.tick(T0, codex=(50, T0 + 5 * H))
        cfg = read_cfg(self.home)
        cfg["agent"]["reasoning_overrides"]["some-other-model"] = "low"
        (self.home / "config.yaml").write_text(yaml.safe_dump(cfg))
        self.tick(T0 + 5 * H + M, codex=(100, T0 + 7 * 24 * H))
        ro = read_cfg(self.home)["agent"].get("reasoning_overrides") or {}
        self.assertEqual(ro.get("some-other-model"), "low")
        self.assertNotIn(CODEX_MODEL["default"], ro)

    def test_bad_priority_type_fails_safe_instead_of_crashing(self):
        self.tick(T0, codex=(50, T0 + 5 * H))
        sp = runtime.data_dir(self.home) / "settings.json"
        s = json.loads(sp.read_text())
        s["rules"][0]["priority"] = None
        sp.write_text(json.dumps(s))
        st = self.tick(T0 + 5 * M, codex=(50, T0 + 5 * H))
        self.assertIn("settings", st["error"])
        self.assertTrue(core.models_equal(read_cfg(self.home)["model"], BASE_MODEL))


class CoreEdges(unittest.TestCase):
    def test_missing_clock_does_not_run_while_provider_failed(self):
        from tests.helpers import RULES
        rules = core.parse_rules(RULES)
        st = {"active": {"rule_id": rules[0].id, "window_key": rules[0].window_key,
                         "reset_at": (T0 + 5 * H).isoformat(), "applied_model": rules[0].model,
                         "model_name": rules[0].model_name, "effort": "high"}}
        # Grace starts only once the provider reads cleanly; see runtime fix.
        s = core.parse_quota_payload(payload(T0, codex=None))
        self.assertEqual(core.end_reason(st["active"], rules, s, core.DEFAULT_SETTINGS, T0), "")

    def test_reset_text_variants(self):
        self.assertIsNone(core.parse_reset("resets in 2h 30m", None))
        self.assertEqual(core.parse_reset("weekly reset 2026-12-14T15:00:00Z; x", None),
                         T0 + 6 * H)
        # Unknown abbreviation falls back to the relative part.
        self.assertEqual(core.parse_reset("resets in 1h 0m (2026-12-14 23:00 NZDT)", T0), T0 + H)
        # Naive ISO is not trusted.
        self.assertIsNone(core.parse_reset("reset 2026-12-14T15:00:00", None))


if __name__ == "__main__":
    unittest.main()
