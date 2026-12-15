"""booster-runner.py run the way Ares runs it: `python3 - <op> <uuid>` with the script on stdin.

A disposable HOME holds a minimal ~/.hermes, stub `hermes`, `launchctl` and `systemctl` record
what they are asked to do, and the Hermes Python is this interpreter (it needs PyYAML or
ruamel.yaml, as the real Hermes venv has).
"""
import base64
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import textwrap
import unittest
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
RUNNER = (HERE / "booster-runner.py").read_text()
DART = (HERE.parent.parent / "lib/core/services/model_booster_runner.dart").read_text()

STUB_HERMES = textwrap.dedent("""\
    #!{py}
    import json, os, sys
    from pathlib import Path
    log = Path(os.environ["STUB_LOG"]); log.open("a").write("hermes " + " ".join(sys.argv[1:]) + "\\n")
    cfg = Path(os.environ["HERMES_HOME"]) / "config.yaml"
    if sys.argv[1:3] in (["plugins", "enable"], ["plugins", "disable"]):
        if os.environ.get("STUB_ENABLE_FAILS"): sys.exit(1)
        data = json.loads(cfg.read_text())
        enabled = [p for p in data.setdefault("plugins", {{}}).get("enabled", []) if p != sys.argv[3]]
        if sys.argv[2] == "enable": enabled.append(sys.argv[3])
        data["plugins"]["enabled"] = enabled
        cfg.write_text(json.dumps(data))
    """)
STUB_SCHED = textwrap.dedent("""\
    #!/bin/sh
    echo "$(basename "$0") $*" >> "$STUB_LOG"
    m="$STUB_DIR/loaded"
    case "$*" in
      *bootstrap*|*"enable --now"*) touch "$m" ;;
      *bootout*|*"disable --now"*) rm -f "$m" ;;
      print*) [ -f "$m" ] || exit 113 ;;
      *is-active*) if [ -f "$m" ]; then echo active; else echo inactive; exit 3; fi ;;
    esac
    exit 0
    """)


class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="booster-runner-"))
        self.addCleanup(shutil.rmtree, self.root, True)
        self.home = self.root / "home"
        self.hh = self.home / ".hermes"
        (self.hh / "hermes-agent" / "venv" / "bin").mkdir(parents=True)
        # A wrapper, not a symlink: a venv's copied python cannot find its stdlib elsewhere.
        py = self.hh / "hermes-agent" / "venv" / "bin" / "python"
        py.write_text(f'#!/bin/sh\nexec "{sys.executable}" "$@"\n')
        py.chmod(0o755)
        # JSON is valid YAML, so the stub hermes can edit the file without a YAML library.
        (self.hh / "config.yaml").write_text(json.dumps(
            {"model": {"default": "base-model", "provider": "base-provider"}, "plugins": {"enabled": []}}))
        self.bin = self.root / "bin"
        self.bin.mkdir()
        local_bin = self.home / ".local" / "bin"
        local_bin.mkdir(parents=True)
        for name, text in (("hermes", STUB_HERMES.format(py=sys.executable)),
                           ("launchctl", STUB_SCHED), ("systemctl", STUB_SCHED)):
            target = (local_bin if name == "hermes" else self.bin) / name
            target.write_text(text)
            target.chmod(0o755)
        self.log = self.root / "calls.log"

    def run_op(self, op, runner=RUNNER, action=None, extra_env=None):
        env = {"HOME": str(self.home), "PATH": f"{self.bin}:/usr/bin:/bin",
               "STUB_LOG": str(self.log), "STUB_DIR": str(self.root), **(extra_env or {})}
        p = subprocess.run([sys.executable, "-", op, action or str(uuid.uuid4())], input=runner,
                           capture_output=True, text=True, env=env, timeout=180)
        self.assertEqual(p.stdout.count("\n"), 1, p.stdout + p.stderr)
        return p.returncode, json.loads(p.stdout)

    def calls(self):
        return self.log.read_text() if self.log.exists() else ""

    def settings(self):
        return json.loads((self.hh / "plugin-data/model-booster/settings.json").read_text())

    # ── contract ────────────────────────────────────────────────────────────────────────────
    def test_pin_matches_runner_bytes(self):
        sha = re.search(r"modelBoosterRunnerSha256 =\s*'([0-9a-f]{64})'", DART).group(1)
        self.assertEqual(sha, hashlib.sha256(RUNNER.encode()).hexdigest())
        embedded = re.search(r"modelBoosterRunnerPython = r'''(.*)''';", DART, re.S).group(1)
        self.assertEqual(embedded, RUNNER)

    def test_bad_requests_are_refused_without_side_effects(self):
        for op, action in (("rm", None), ("install", "not-a-uuid"), ("install", "../../x")):
            rc, r = self.run_op(op, action=action)
            self.assertEqual((rc, r["state"], r["reason"]), (2, "refused", "bad_request"))
        self.assertFalse((self.hh / "plugins").exists())
        self.assertEqual(self.calls(), "")

    def test_missing_hermes_is_refused(self):
        (self.hh / "config.yaml").unlink()
        _, r = self.run_op("install")
        self.assertEqual((r["state"], r["reason"]), ("refused", "hermes_not_found"))
        self.assertFalse((self.hh / "plugins").exists())

    # ── lifecycle ───────────────────────────────────────────────────────────────────────────
    def test_inspect_install_mode_uninstall(self):
        _, r = self.run_op("inspect")
        self.assertEqual(r["state"], "inspected")
        self.assertFalse(r["status"]["installed"])
        self.assertEqual(r["status"]["scheduler"], "missing")

        action = str(uuid.uuid4())
        _, r = self.run_op("install", action=action)
        s = r["status"]
        self.assertEqual((r["state"], r["action"], r["scheduled"]), ("done", action, "loaded"))
        self.assertTrue(s["installed"] and s["managed"] and s["enabled"])
        self.assertEqual(s["installed_sha256"], r["bundle_sha256"])
        self.assertEqual((s["scheduler"], s["mode"], s["rules"]), ("loaded", "observe", 0))
        self.assertEqual(s["main_model"], "base-provider/base-model")
        self.assertEqual(s["last_decision"], "none")  # the first tick ran
        self.assertEqual(self.settings()["rules"], [])
        self.assertTrue((self.hh / "plugins/model-booster/model_booster/core.py").is_file())
        self.assertFalse(list((self.hh / "plugins").glob(f".model-booster-{action}")))
        self.assertIn("hermes plugins enable model-booster", self.calls())

        _, r = self.run_op("activate")
        self.assertEqual((r["state"], r["status"]["mode"]), ("done", "active"))
        _, r = self.run_op("observe")
        self.assertEqual(r["status"]["mode"], "observe")

        _, r = self.run_op("uninstall")
        s = r["status"]
        self.assertEqual(r["state"], "done")
        self.assertFalse(s["installed"] or s["enabled"])
        self.assertEqual(s["scheduler"], "missing")
        self.assertTrue((self.hh / "plugin-data/model-booster/settings.json").exists())  # kept
        self.assertFalse((self.hh / "plugin-data/model-booster/control.json").exists())  # restored
        self.assertTrue((self.hh / "plugins/.model-booster-previous/plugin.yaml").exists())
        self.assertIn("hermes plugins disable model-booster", self.calls())

        _, r = self.run_op("activate")
        self.assertEqual((r["state"], r["reason"]), ("refused", "not_installed"))

    def test_update_keeps_settings_and_previous_copy(self):
        self.run_op("install")
        custom = self.settings()
        custom["rules"] = [{"id": "x", "provider": "p", "window": "W",
                            "model": {"default": "m", "provider": "p"}}]
        (self.hh / "plugin-data/model-booster/settings.json").write_text(json.dumps(custom))
        (self.hh / "plugins/model-booster/local-note.txt").write_text("old copy")
        _, r = self.run_op("install")
        self.assertEqual(r["state"], "done")
        self.assertEqual(self.settings()["rules"][0]["id"], "x")
        self.assertEqual(r["status"]["rules"], 1)
        self.assertTrue((self.hh / "plugins/.model-booster-previous/local-note.txt").exists())
        self.assertFalse((self.hh / "plugins/model-booster/local-note.txt").exists())

    def test_enable_failure_is_reported(self):
        _, r = self.run_op("install", extra_env={"STUB_ENABLE_FAILS": "1"})
        self.assertEqual((r["state"], r["reason"]), ("refused", "plugin_enable_failed"))

    # ── integrity ───────────────────────────────────────────────────────────────────────────
    def _runner_with_bundle(self, data, sha=None):
        sha = sha or hashlib.sha256(data).hexdigest()
        out = re.sub(r'BUNDLE_SHA256 = "[0-9a-f]{64}"', f'BUNDLE_SHA256 = "{sha}"', RUNNER)
        return re.sub(r'BUNDLE = "[A-Za-z0-9+/=]+"',
                      lambda _: f'BUNDLE = "{base64.b64encode(data).decode()}"', out)

    def test_tampered_bundle_is_refused(self):
        good = re.search(r'BUNDLE_SHA256 = "([0-9a-f]{64})"', RUNNER).group(1)
        _, r = self.run_op("install", runner=self._runner_with_bundle(b"not the plugin", sha=good))
        self.assertEqual((r["state"], r["reason"]), ("refused", "bundle_corrupt"))
        self.assertFalse((self.hh / "plugins/model-booster").exists())

    def test_path_traversal_bundle_is_refused(self):
        raw = io.BytesIO()
        with tarfile.open(fileobj=raw, mode="w:gz") as tar:
            info = tarfile.TarInfo("../../escaped.txt")
            info.size = 3
            tar.addfile(info, io.BytesIO(b"bad"))
        _, r = self.run_op("install", runner=self._runner_with_bundle(raw.getvalue()))
        self.assertEqual((r["state"], r["reason"]), ("refused", "bundle_corrupt"))
        self.assertFalse(list(self.root.rglob("escaped.txt")))
        self.assertFalse((self.hh / "plugins/model-booster").exists())

    def test_concurrent_runner_is_refused(self):
        import fcntl
        d = self.hh / "plugin-data/model-booster"
        d.mkdir(parents=True)
        with open(d / "runner.lock", "w") as f:
            fcntl.flock(f, fcntl.LOCK_EX)
            _, r = self.run_op("install")
        self.assertEqual((r["state"], r["reason"]), ("refused", "busy"))
        self.assertFalse((self.hh / "plugins/model-booster").exists())


if __name__ == "__main__":
    unittest.main()
