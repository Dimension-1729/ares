import io
import json
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

from scripts import check_hermes_upstream as mod


class UpstreamDriftTest(unittest.TestCase):
    def test_caught_up_when_neither_side_is_behind(self):
        report = mod.summarize(
            "abc1234",
            {"ahead_by": 0, "behind_by": 0},
            "def5678",
            {"ahead_by": 0, "behind_by": 3},
        )
        self.assertFalse(report["behind"])
        self.assertEqual(report["fork_commits_not_upstream"], 3)

    def test_mobile_pin_behind_is_drift(self):
        report = mod.summarize(
            "13bed071c448c7b2d63a89cc1db1eae2005aaf35",
            {"ahead_by": 1149, "behind_by": 0},
            "dc723f2eb5654229d6c9c0cbd9a4ce9f709bfcc9",
            {"ahead_by": 0, "behind_by": 5},
        )
        self.assertTrue(report["behind"])
        self.assertEqual(report["mobile_pin_behind"], 1149)

    def test_fork_main_behind_keeps_unique_commits_visible(self):
        report = mod.summarize(
            "13bed071c448c7b2d63a89cc1db1eae2005aaf35",
            {"ahead_by": 0, "behind_by": 0},
            "dc723f2eb5654229d6c9c0cbd9a4ce9f709bfcc9",
            {"ahead_by": 78, "behind_by": 5},
        )
        self.assertTrue(report["behind"])
        self.assertEqual(report["fork_main_behind"], 78)
        self.assertEqual(report["fork_commits_not_upstream"], 5)
        json.dumps(report)

    def test_rejects_non_sha_commit_inputs(self):
        with self.assertRaises(ValueError):
            mod.summarize(
                "../../evil",
                {"ahead_by": 0, "behind_by": 0},
                "def5678",
                {"ahead_by": 0, "behind_by": 0},
            )
        with self.assertRaises(ValueError):
            mod.summarize(
                "abc1234",
                {"ahead_by": 0, "behind_by": 0},
                "main?token=leak",
                {"ahead_by": 0, "behind_by": 0},
            )

    def test_live_report_and_main_offline_with_lock_fixture(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            lock_path = root / mod.LOCK
            lock_path.parent.mkdir(parents=True, exist_ok=True)
            lock_path.write_text(
                json.dumps(
                    {
                        "hermes_fork": {
                            "upstream_base_commit": "13bed071c448c7b2d63a89cc1db1eae2005aaf35"
                        }
                    }
                )
            )
            responses = [
                {"ahead_by": 4, "behind_by": 0},
                {"sha": "dc723f2eb5654229d6c9c0cbd9a4ce9f709bfcc9"},
                {"ahead_by": 0, "behind_by": 2},
            ]
            seen_args = []

            def fake_gh(args):
                seen_args.append(args)
                return responses.pop(0)

            buf = io.StringIO()
            with (
                patch.object(mod, "_gh_json", side_effect=fake_gh),
                patch("sys.argv", ["check_hermes_upstream.py", "--root", str(root)]),
                redirect_stdout(buf),
            ):
                code = mod.main()

            self.assertEqual(code, 2)
            payload = json.loads(buf.getvalue())
            self.assertTrue(payload["behind"])
            self.assertEqual(payload["mobile_pin_behind"], 4)
            self.assertEqual(payload["fork_commits_not_upstream"], 2)
            self.assertEqual(len(seen_args), 3)


if __name__ == "__main__":
    unittest.main()
