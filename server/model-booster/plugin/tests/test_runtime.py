"""Runtime lifecycle against a disposable HERMES_HOME, writing through the REAL `hermes config set`."""
import json
import shutil
import tempfile
import unittest
from datetime import timedelta
from pathlib import Path

from model_booster import runtime
from tests.helpers import BASE_MODEL, CODEX_MODEL, KIMI_MODEL, T0, make_home, payload, read_cfg, write_usage

H = timedelta(hours=1)
M = timedelta(minutes=1)
HERMES = shutil.which("hermes")


class FailingWriter(runtime.ConfigWriter):
    def set_model(self, model):
        raise RuntimeError("simulated write failure")


@unittest.skipUnless(HERMES, "needs the hermes CLI (real `hermes config set` round trips)")
class RuntimeTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="mb-rt-"))
        self.addCleanup(shutil.rmtree, self.root, True)

    def home(self, **kw):
        return make_home(self.root, hermes_bin=HERMES, overrides=kw.pop("overrides", {"some-model": "low"}),
                         **kw)

    def tick(self, home, now, **usage):
        write_usage(self.root, payload(now, **usage))
        return runtime.tick(now=now, home=home)

    def events(self, home):
        return [e["action"] for e in reversed(runtime.read_events(100, home))]

    def test_full_lifecycle_start_then_exhaust_restores_exactly(self):
        home = self.home()
        before = (home / "config.yaml").read_text()
        st = self.tick(home, T0, codex=(60, T0 + 6 * H))
        cfg = read_cfg(home)
        self.assertEqual(cfg["model"], CODEX_MODEL)
        self.assertEqual(cfg["agent"]["reasoning_overrides"], {"some-model": "low", "gpt-6.1-sol-900k": "high"})
        self.assertEqual(cfg["agent"]["reasoning_effort"], "medium")  # global effort untouched
        self.assertEqual(st["active"]["rule_id"], "codex-personal")
        # still boosting while allowance remains
        self.tick(home, T0 + H, codex=(30, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["model"], CODEX_MODEL)
        # runs out -> back to baseline exactly
        st = self.tick(home, T0 + 2 * H, codex=(0.5, T0 + 6 * H))
        cfg = read_cfg(home)
        self.assertEqual(cfg["model"], BASE_MODEL)
        self.assertEqual(cfg["agent"]["reasoning_overrides"], {"some-model": "low"})
        self.assertIsNone(st["active"])
        self.assertEqual(self.events(home), ["start", "revert"])
        self.assertEqual(yaml_sections(before), yaml_sections((home / "config.yaml").read_text()))
        # same cycle is not re-boosted even if the meter wobbles back up
        self.tick(home, T0 + 3 * H, codex=(6, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)

    def test_reset_with_no_data_reverts_by_time(self):
        home = self.home()
        self.tick(home, T0, codex=(60, T0 + 6 * H))
        (self.root / "usage.json").write_text("not json")  # quota page down
        runtime.tick(now=T0 + 5 * H, home=home)
        self.assertEqual(read_cfg(home)["model"], CODEX_MODEL)
        runtime.tick(now=T0 + 6 * H, home=home)
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)

    def test_switch_keeps_original_baseline(self):
        home = self.home()
        self.tick(home, T0, codex=(60, T0 + 4 * H), kimi=(80, T0 + 20 * H))
        self.assertEqual(read_cfg(home)["model"], CODEX_MODEL)
        self.tick(home, T0 + H, codex=(0, T0 + 4 * H), kimi=(80, T0 + 20 * H))
        cfg = read_cfg(home)
        self.assertEqual(cfg["model"], KIMI_MODEL)
        self.assertEqual(cfg["agent"]["reasoning_overrides"], {"some-model": "low", "kimi-k3.1-pro": "high"})
        self.tick(home, T0 + 20 * H, codex=(100, T0 + 7 * 24 * H), kimi=(100, T0 + 30 * 24 * H))
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)
        self.assertEqual(self.events(home), ["start", "switch", "revert"])

    def test_observe_mode_never_writes(self):
        home = self.home(mode="observe")
        before = (home / "config.yaml").read_text()
        for i in range(3):
            st = self.tick(home, T0 + i * 5 * M, codex=(60, T0 + 6 * H))
        self.assertEqual((home / "config.yaml").read_text(), before)
        self.assertEqual(self.events(home), ["would_start"])  # logged once, not every tick
        self.assertTrue(st["rules"][0]["eligible"])

    def test_user_change_is_respected(self):
        home = self.home()
        self.tick(home, T0, codex=(60, T0 + 6 * H))
        mine = {"default": "claude-opus-5-5[1m]", "provider": "claude-subscription-directsdk-experimental"}
        runtime.ConfigWriter(home, HERMES).set_model(mine)
        self.tick(home, T0 + H, codex=(50, T0 + 6 * H))
        cfg = read_cfg(home)
        self.assertEqual(cfg["model"], mine)
        self.assertEqual(cfg["agent"]["reasoning_overrides"], {"some-model": "low"})
        self.tick(home, T0 + 2 * H, codex=(40, T0 + 6 * H))   # no re-boost this cycle
        self.assertEqual(read_cfg(home)["model"], mine)
        self.assertEqual(self.events(home), ["start", "abandon"])

    def test_pause_reverts_and_resume_reboosts(self):
        home = self.home()
        self.tick(home, T0, codex=(60, T0 + 6 * H))
        runtime.set_paused(True, home)
        self.tick(home, T0 + H, codex=(50, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)
        self.tick(home, T0 + 2 * H, codex=(50, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)
        runtime.set_paused(False, home)
        self.tick(home, T0 + 3 * H, codex=(50, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["model"], CODEX_MODEL)

    def test_write_failure_keeps_state_and_retries(self):
        home = self.home()
        write_usage(self.root, payload(T0, codex=(60, T0 + 6 * H)))
        st = runtime.tick(now=T0, home=home, writer_factory=FailingWriter)
        self.assertIn("simulated write failure", st["error"])
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)
        self.assertIsNone(st["active"])  # nothing was written, so nothing is recorded as boosted
        st = runtime.tick(now=T0 + 5 * M, home=home)  # retried and succeeds
        self.assertEqual(read_cfg(home)["model"], CODEX_MODEL)
        self.assertFalse(st["error"])
        st = runtime.tick(now=T0 + 6 * H, home=home)
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)

    def test_missing_effort_entry_is_healed(self):
        home = self.home()
        self.tick(home, T0, codex=(60, T0 + 6 * H))
        runtime.ConfigWriter(home, HERMES).set_overrides({"some-model": "low"})
        self.tick(home, T0 + H, codex=(50, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["agent"]["reasoning_overrides"]["gpt-6.1-sol-900k"], "high")
        self.assertEqual(self.events(home), ["start", "heal"])

    def test_concurrent_tick_is_refused(self):
        import fcntl
        home = self.home()
        with open(runtime.data_dir(home) / "tick.lock", "w") as f:
            fcntl.flock(f, fcntl.LOCK_EX)
            with self.assertRaises(runtime.Busy):
                runtime.tick(now=T0, home=home)

    def test_bad_settings_never_write(self):
        home = self.home()
        before = (home / "config.yaml").read_text()
        (runtime.data_dir(home) / "settings.json").write_text(json.dumps({"rules": [{"id": "x"}]}))
        st = runtime.tick(now=T0, home=home)
        self.assertIn("settings", st["error"])
        self.assertEqual((home / "config.yaml").read_text(), before)

    def test_settings_broken_mid_boost_reverts(self):
        home = self.home()
        self.tick(home, T0, codex=(60, T0 + 6 * H))
        self.assertEqual(read_cfg(home)["model"], CODEX_MODEL)
        (runtime.data_dir(home) / "settings.json").write_text("{broken")
        runtime.tick(now=T0 + H, home=home)
        self.assertEqual(read_cfg(home)["model"], BASE_MODEL)


def yaml_sections(text):
    import yaml
    d = yaml.safe_load(text)
    return d["model"], d["agent"]


if __name__ == "__main__":
    unittest.main()
