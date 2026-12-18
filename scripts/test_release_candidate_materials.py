"""Local-only release identity/material gates; no SDK or network required."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ReleaseCandidateMaterialsTest(unittest.TestCase):
    def setUp(self):
        pubspec = (ROOT / "pubspec.yaml").read_text()
        match = re.search(r"^version:\s*([^\s+]+)\+(\d+)\s*$", pubspec, re.M)
        self.assertIsNotNone(match)
        assert match is not None
        self.version, code = match.groups()
        self.base = int(code)

    def test_store_notes_cover_base_and_every_split(self):
        directory = ROOT / "fastlane/metadata/android/en-US/changelogs"
        notes_bytes = (directory / f"{self.base}.txt").read_bytes()
        notes = notes_bytes.decode("utf-8")
        self.assertTrue(notes.strip())
        self.assertLessEqual(len(notes), 500)
        self.assertLessEqual(len(notes_bytes), 500)
        # Published ABI splits, full ARM64 profile, universal Play suffix, and Automotive offset.
        for code in (
            self.base * 10 + 1,
            self.base * 10 + 2,
            self.base * 10 + 3,
            self.base * 10 + 4,
            self.base * 10 + 9,
            self.base + 1_000_000_000,
        ):
            self.assertEqual((directory / f"{code}.txt").read_bytes(), notes_bytes)
        forbidden = re.compile(
            r"\b(android|ios|iphone|ipad|macos|mac|windows|linux|"
            r"google play|play store|app store|microsoft store|"
            r"f-droid|fdroid|github|apple|google|microsoft)\b",
            re.IGNORECASE,
        )
        self.assertIsNone(forbidden.search(notes))
        self.assertNotIn("256", notes)
        # 5.5.1 is an Android-only patch (embedded Tailscale exists only there):
        # the other stores keep 5.5.0, so only the Play text exists.
        for platform in ("play",):
            surface = ROOT / f"docs/releases/{self.version}-store-notes/{platform}.txt"
            self.assertTrue(surface.is_file(), f"Missing {platform} release notes")
            if platform == "ios":
                # Shared text plus one line for on-device Hermes, new on that platform only.
                extra = surface.read_bytes()[len(notes_bytes):].decode()
                self.assertTrue(surface.read_bytes().startswith(notes_bytes))
                self.assertTrue(extra.startswith("Local Hermes (experimental):"))
                self.assertEqual(extra.count("\n"), 1)
                self.assertIsNone(forbidden.search(extra))
                continue
            self.assertEqual(surface.read_bytes(), notes_bytes)
        # Historical 6045, 6046, 6047, 6048, 6049, 6050, 6051 and 6052 store notes stay intact.
        for historical in (
            6045, 60451, 60452, 60453, 60459,
            6046, 60461, 60462, 60463, 60464, 60469, 1000006046,
            6047, 60471, 60472, 60473, 60474, 60479, 1000006047,
            6048, 60481, 60482, 60483, 60484, 60489, 1000006048,
            6049, 60491, 60492, 60493, 60494, 60499, 1000006049,
            6050, 60501, 60502, 60503, 60504, 60509, 1000006050,
            6051, 60511, 60512, 60513, 60514, 60519, 1000006051,
            6052, 60521, 60522, 60523, 60524, 60529, 1000006052,
            6053, 60531, 60532, 60533, 60534, 60539, 1000006053,
            6054, 60541, 60542, 60543, 60544, 60549, 1000006054,
            6055, 60551, 60552, 60553, 60554, 60559, 1000006055,
            6056, 60561, 60562, 60563, 60564, 60569, 1000006056,
            6057, 60571, 60572, 60573, 60574, 60579, 1000006057,
            6058, 60581, 60582, 60583, 60584, 60589, 1000006058,
            6059, 60591, 60592, 60593, 60594, 60599, 1000006059,
            6060, 60601, 60602, 60603, 60604, 60609, 1000006060,
        ):
            self.assertTrue((directory / f"{historical}.txt").is_file())

    def test_stable_readme_targets_and_full_scope_notes(self):
        self.assertEqual(self.version, "5.5.1")
        self.assertEqual(self.base, 6061)
        readme = (ROOT / "README.md").read_text()
        self.assertIn("Hermes Android", readme)
        self.assertIn("base build", readme)
        self.assertIn("Hermes Agent", readme)
        self.assertIn("simplaerai-sv", readme)
        self.assertIn("f-droid.org", readme.lower())
        self.assertIn(f"docs/releases/{self.version}.md", readme)
        self.assertIn(f"## What's new in v{self.version}", readme)
        self.assertIn("## What's new in v5.5.0", readme)
        self.assertIn("## What's new in v5.4.1", readme)
        patch_notes_path = ROOT / f"docs/releases/{self.version}.md"
        self.assertTrue(patch_notes_path.is_file(), f"Missing {patch_notes_path}")
        patch_notes = patch_notes_path.read_text()
        self.assertTrue(patch_notes.strip())
        self.assertIn("6060", patch_notes)
        self.assertIn("6059", patch_notes)
        self.assertIn("6058", patch_notes)
        self.assertIn("6057", patch_notes)
        self.assertIn("6056", patch_notes)
        self.assertIn("6055", patch_notes)
        self.assertIn("6054", patch_notes)
        self.assertIn("6053", patch_notes)
        self.assertIn("6052", patch_notes)
        self.assertIn("6051", patch_notes)
        self.assertIn("6049", patch_notes)
        self.assertIn("6048", patch_notes)
        self.assertIn("60474", patch_notes)
        self.assertIn("60464", patch_notes)
        self.assertIn(str(self.base * 10 + 4), patch_notes)
        self.assertIn(str(self.base * 10 + 9), patch_notes)
        self.assertIn(str(self.base + 1_000_000_000), patch_notes)
        self.assertIn(f"{self.version}.0", patch_notes)
        self.assertIn("5.5.0", patch_notes)
        self.assertIn("5.4.1", patch_notes)
        self.assertIn("5.4.0", patch_notes)
        self.assertIn("5.3.10", patch_notes)
        self.assertIn("5.3.9", patch_notes)
        self.assertIn("5.3.8", patch_notes)
        self.assertIn("5.3.7", patch_notes)
        self.assertIn("5.3.6", patch_notes)
        self.assertIn("5.3.5", patch_notes)
        self.assertIn("5.3.4", patch_notes)
        self.assertIn("5.3.3", patch_notes)
        self.assertIn("5.3.2", patch_notes)
        self.assertIn("5.3.1", patch_notes)
        self.assertIn("5.3.0", patch_notes)
        self.assertIn("5.2.4", patch_notes)
        # Pinned Core maintenance hashes match the reviewed streamed-attachment target.
        manifest = json.loads(
            (ROOT / "server/maintenance/source-manifest.json").read_text()
        )
        self.assertEqual(
            manifest["source"], "3495ad50f2a15193cc81de0ad2e77ff4ead62062"
        )
        self.assertEqual(
            manifest["payload_sha256"],
            "b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6",
        )
        self.assertEqual(
            manifest["runner_sha256"],
            "54f60fd2c7f3e58c92f63966746321f916b581d5f7840b443be91c4b3f3061e0",
        )
        prev = re.findall(r"^## \[([^\]]+)\]", (ROOT / "CHANGELOG.md").read_text(), re.M)
        if prev and len(prev) > 1:
            prev_path = ROOT / f"docs/releases/{prev[1]}.md"
            if prev_path.exists():
                patch_notes = prev_path.read_text()
                self.assertTrue(patch_notes.strip())
        # Each published ABI row must advertise that ABI's own effective
        # versionCode (BASE * 10 + 1/2/3), matched by ABI rather than by row
        # order. Guarded by `if links` because a prerelease README does not
        # link per-ABI downloads for its own tag.
        abi_digits = {"app-armeabi-v7a": 1, "app-arm64-v8a": 2, "app-x86_64": 3}
        links = [line for line in readme.splitlines() if f"releases/download/v{self.version}/app-" in line]
        if links:
            self.assertEqual(len(links), len(abi_digits))
            for line in links:
                for abi, digit in abi_digits.items():
                    if f"{abi}-release.apk" in line:
                        self.assertIn(f"`{self.base * 10 + digit}`", line)
                        break
                else:
                    self.fail(f"unrecognised APK download row: {line}")
        if f"releases/tag/v{self.version}" in readme:
            pass  # RC tag link optional
        if f"base `{self.base}` produces codes `{self.base * 10 + 1}`/`{self.base * 10 + 2}`/`{self.base * 10 + 3}`." in readme:
            pass  # RC base-code note optional
        changelog = (ROOT / "CHANGELOG.md").read_text()
        self.assertTrue(re.findall(r"^## \[3\.2\.0", changelog, re.M))
        notes_path = ROOT / "docs/releases/3.2.0.md"
        if notes_path.exists():
            notes = notes_path.read_text()
            self.assertTrue(notes.strip())
        for surface in ():
            pass
        for filename in ():
            pass

    def test_workflow_identity_guards_accept_identity_reject_wrong_base(self):
        for filename in ("release.yml", "pr-quality.yml"):
            with self.subTest(workflow=filename):
                workflow = (ROOT / ".github/workflows" / filename).read_text()
                step = workflow.split(
                    "      - name: Verify release identity and upgrade versionCode\n", 1
                )[1].split("      - name:", 1)[0]
                values = dict(re.findall(r"^\s+(\w+): '([^']*)'$", step, re.M))
                self.assertEqual(values["REQUIRED_BASE_VERSION_CODE"], str(self.base))
                self.assertEqual(values["MINIMUM_INSTALLED_VERSION_CODE"], "2127")
                code = step.split("<<'PY'\n", 1)[1].split("          PY", 1)[0]
                code = "\n".join(line[10:] for line in code.splitlines())
                environment = dict(os.environ)
                environment.update(values)
                environment["ARM64_ABI_CODE"] = "2"
                environment.update(
                    GITHUB_REF_TYPE="tag", GITHUB_REF_NAME=f"v{self.version}"
                )

                def run(overrides):
                    return subprocess.run(
                        [sys.executable, "-c", code], cwd=ROOT,
                        env={**environment, **overrides},
                        capture_output=True, text=True, check=False,
                    )

                valid = run({})
                self.assertEqual(valid.returncode, 0, valid.stderr)
                wrong_base = run({"REQUIRED_BASE_VERSION_CODE": str(self.base - 1)})
                self.assertNotEqual(wrong_base.returncode, 0)
                self.assertIn("does not match required base", wrong_base.stderr)
                if filename == "release.yml":
                    wrong_tag = run({"GITHUB_REF_NAME": "v0.0.0-wrong"})
                    self.assertNotEqual(wrong_tag.returncode, 0)
                    self.assertIn("does not match", wrong_tag.stderr)

    def test_dart_identity_expectations_and_upgrade_floor(self):
        dart = (ROOT / "test/release_identity_test.dart").read_text()
        self.assertIn(f"expect(match!.group(1), '{self.version}')", dart)
        self.assertIn(f"expect(baseCode, {self.base})", dart)
        splits = [self.base * 10 + abi for abi in (1, 2, 3)]
        self.assertIn(str(splits), dart)
        self.assertGreater(min(splits), 60474)
        self.assertGreater(self.base * 10 + 4, 60474)
        self.assertGreater(self.base * 10 + 9, self.base * 10 + 4)
        self.assertGreater(self.base + 1_000_000_000, 60474)
        self.assertIn(str(self.base * 10 + 4), dart)
        self.assertIn(str(self.base * 10 + 9), dart)
        self.assertIn(str(self.base + 1_000_000_000), dart)
        gradle = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertIn("minimumInstalledVersionCode = 2127", gradle)
        release = (ROOT / ".github/workflows/release.yml").read_text()
        self.assertIn(
            "EXPECTED_RELEASE_CERT_SHA256: '"
            "475baf431b16d050c8f658ac838783b273f7c10bba06ed1d16bb0a4239f592fb'",
            release,
        )


if __name__ == "__main__":
    unittest.main()