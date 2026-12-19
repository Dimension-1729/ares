"""Guards for CI workflows and ICU plural sources.

Run: python -m pytest python_tests/test_ci_and_l10n_guards.py
"""

from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORKFLOWS = ROOT / ".github" / "workflows"
FLUTTER_ACTION_SHA = "65e5822761c45b7f5db6a348c78e39e77e3ff2dc"


class WorkflowGuards(unittest.TestCase):
    def workflows(self):
        return sorted(WORKFLOWS.glob("*.yml")) + sorted(WORKFLOWS.glob("*.yaml"))

    def test_flutter_action_is_pinned_to_a_full_commit(self):
        uses = []
        for path in self.workflows():
            for line in path.read_text("utf-8").splitlines():
                if "subosito/flutter-action@" in line:
                    uses.append((path.name, line.strip()))
        self.assertTrue(uses, "no flutter-action use found")
        for name, line in uses:
            self.assertIn(f"subosito/flutter-action@{FLUTTER_ACTION_SHA}", line, name)
            self.assertIn("# v2.24.0", line, name)

    def test_pub_get_enforces_the_lockfile(self):
        for path in self.workflows():
            for line in path.read_text("utf-8").splitlines():
                if re.search(r"\bflutter pub get\b", line):
                    self.assertIn("--enforce-lockfile", line, f"{path.name}: {line.strip()}")

    def test_parked_and_play_suites_run_once_in_pr_quality(self):
        text = (WORKFLOWS / "pr-quality.yml").read_text("utf-8")
        self.assertEqual(text.count("test_play/play_distribution_test.dart"), 1)
        self.assertNotIn("test_automotive/parked_ui_test.dart", text)
        self.assertEqual(text.count("--dart-define=ARES_PARKED_AUTOMOTIVE=true test_automotive"), 1)


class PluralGuards(unittest.TestCase):
    """gen_l10n maps an `=1` arm to the `one` category. In Slavic locales `one`
    also covers 21, 31 and so on, so `=1` next to `one` collides, and `=1` with
    a literal 1 shows "1" for 21. Russian and Ukrainian use `one{{count} ...}`."""

    def test_no_exact_one_arm_in_slavic_plural_categories(self):
        for locale in ("ru", "uk"):
            data = json.loads((ROOT / "lib" / "l10n" / f"app_{locale}.arb").read_text("utf-8"))
            for key, value in data.items():
                if key.startswith("@") or not isinstance(value, str):
                    continue
                if "plural," not in value or "=1{" not in value:
                    continue
                self.assertFalse(
                    "one{" in value or "few{" in value or "many{" in value,
                    f"app_{locale}.arb {key}: =1 beside one/few/many",
                )


if __name__ == "__main__":
    unittest.main()
