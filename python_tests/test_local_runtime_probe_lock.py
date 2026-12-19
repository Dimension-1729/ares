"""TDD tests for local-runtime lock, Android wheel tag, licence, and staging validators."""

from __future__ import annotations

import hashlib
import io
import json
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path

# Import from the repository root whatever directory pytest or unittest runs in.
_REPO_ROOT = Path(__file__).resolve().parents[1]
if str(_REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(_REPO_ROOT))

from tools.local_runtime import probe_lock  # noqa: E402


class ProbeLockValidatorTests(unittest.TestCase):
    def test_rejects_unpinned_or_vcs_requirement(self) -> None:
        lines = [
            "fastapi>=0.104.0,<1",
            "psutil @ git+https://github.com/giampaolo/psutil.git@380bd2b59c67b0e1b04bbf3a90b11744f4f96644",
            "httpx==0.28.1",  # missing --hash=sha256:...
        ]
        errors = probe_lock.validate_requirements_lock(lines)
        self.assertTrue(any("unpinned" in e.lower() for e in errors), errors)
        self.assertTrue(any("vcs" in e.lower() or "git+" in e.lower() for e in errors), errors)
        self.assertTrue(any("hash" in e.lower() for e in errors), errors)

    def test_accepts_pinned_requirement_with_sha256_hash(self) -> None:
        lines = [
            "# verified lock entry",
            "aiohttp==3.14.5 \\",
            "    --hash=sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
        ]
        errors = probe_lock.validate_requirements_lock(lines)
        self.assertEqual(errors, [])

    def test_wheel_tag_compatibility_rejects_linux_and_wrong_cpython_abi(self) -> None:
        # Valid pure Python
        self.assertTrue(
            probe_lock.is_wheel_compatible_with_android(
                "httpx-0.28.1-py3-none-any.whl", target_python="3.14", min_api=24, abi="arm64_v8a"
            )
        )
        # Valid PEP 738 cp314 android arm64 wheel
        self.assertTrue(
            probe_lock.is_wheel_compatible_with_android(
                "aiohttp-3.14.5-cp314-cp314-android_24_arm64_v8a.whl",
                target_python="3.14",
                min_api=24,
                abi="arm64_v8a",
            )
        )
        # Valid abi3 android arm64 wheel
        self.assertTrue(
            probe_lock.is_wheel_compatible_with_android(
                "resvg_py-0.5.0-cp310-abi3-android_24_arm64_v8a.whl",
                target_python="3.14",
                min_api=24,
                abi="arm64_v8a",
            )
        )
        # Reject desktop Linux manylinux wheel
        self.assertFalse(
            probe_lock.is_wheel_compatible_with_android(
                "pydantic_core-2.50.1-cp314-cp314-manylinux_2_17_aarch64.manylinux2014_aarch64.whl",
                target_python="3.14",
                min_api=24,
                abi="arm64_v8a",
            )
        )
        # Reject cp313 wheel for 3.14 target
        self.assertFalse(
            probe_lock.is_wheel_compatible_with_android(
                "cryptography-42.0.8-1-cp313-cp313-android_24_arm64_v8a.whl",
                target_python="3.14",
                min_api=24,
                abi="arm64_v8a",
            )
        )
        # Reject higher API level wheel than min_api
        self.assertFalse(
            probe_lock.is_wheel_compatible_with_android(
                "aiohttp-3.14.5-cp314-cp314-android_28_arm64_v8a.whl",
                target_python="3.14",
                min_api=24,
                abi="arm64_v8a",
            )
        )
        # Reject wrong ABI (x86_64 on arm64_v8a)
        self.assertFalse(
            probe_lock.is_wheel_compatible_with_android(
                "aiohttp-3.14.5-cp314-cp314-android_24_x86_64.whl",
                target_python="3.14",
                min_api=24,
                abi="arm64_v8a",
            )
        )

    def test_hermes_lock_rejects_placeholder_or_non_commit_sha(self) -> None:
        bad = {
            "schema": 1,
            "repository": "https://github.com/NousResearch/hermes-agent",
            "release_tag": "v0.23.6",
            "commit": "main",
            "archive_url": "https://codeload.github.com/NousResearch/hermes-agent/tar.gz/main",
            "archive_sha256": "TBD",
            "license": "MIT",
            "target_python": "3.14",
        }
        errors = probe_lock.validate_hermes_lock(bad)
        self.assertTrue(any("commit" in e.lower() for e in errors), errors)
        self.assertTrue(any("sha256" in e.lower() for e in errors), errors)

    def test_licence_audit_flags_gpl_agpl_and_lgpl_core_dependencies(self) -> None:
        entries = [
            {"name": "httpx", "license": "BSD-3-Clause"},
            {"name": "certifi", "license": "MPL-2.0"},
            {"name": "pillow-heif", "license": "BSD-3-Clause", "bundled_native_license": "GPL-2.0-only AND LGPL-3.0-only"},
            {"name": "example-agpl", "license": "AGPL-3.0-only"},
        ]
        flagged = probe_lock.find_copyleft_flags(entries)
        flagged_names = {f["name"]: f["severity"] for f in flagged}
        self.assertEqual(flagged_names.get("pillow-heif"), "GPL/AGPL_BLOCK")
        self.assertEqual(flagged_names.get("example-agpl"), "GPL/AGPL_BLOCK")
        self.assertEqual(flagged_names.get("certifi"), "WEAK_COPYLEFT_NOTICE")
        self.assertNotIn("httpx", flagged_names)

    def test_stage_hermes_source_rejects_checksum_mismatch_and_traversal(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            # Build a tar.gz with a valid file and a path-traversal member
            tar_path = root / "bad.tar.gz"
            with tarfile.open(tar_path, "w:gz") as tf:
                data = b"x = 1\n"
                ti = tarfile.TarInfo(name="hermes-abc/run_agent.py")
                ti.size = len(data)
                tf.addfile(ti, io.BytesIO(data))
                bad_ti = tarfile.TarInfo(name="hermes-abc/../../evil.py")
                bad_ti.size = len(data)
                tf.addfile(bad_ti, io.BytesIO(data))

            real_sha = hashlib.sha256(tar_path.read_bytes()).hexdigest()
            lock_path = root / "hermes.lock.json"
            commit = "a" * 40
            # Wrong checksum first
            lock_path.write_text(json.dumps({
                "schema": 1,
                "repository": "https://github.com/NousResearch/hermes-agent",
                "release_tag": "v0.23.6",
                "commit": commit,
                "archive_url": f"https://codeload.github.com/NousResearch/hermes-agent/tar.gz/{commit}",
                "archive_sha256": "0" * 64,
                "license": "MIT",
                "target_python": "3.14",
            }))
            with self.assertRaises(ValueError):
                probe_lock.stage_hermes_source(tar_path, lock_path, root / "out1")

            # Correct checksum, but traversal member inside tarball must still be rejected
            lock_path.write_text(json.dumps({
                "schema": 1,
                "repository": "https://github.com/NousResearch/hermes-agent",
                "release_tag": "v0.23.6",
                "commit": commit,
                "archive_url": f"https://codeload.github.com/NousResearch/hermes-agent/tar.gz/{commit}",
                "archive_sha256": real_sha,
                "license": "MIT",
                "target_python": "3.14",
            }))
            with self.assertRaises(ValueError):
                probe_lock.stage_hermes_source(tar_path, lock_path, root / "out2")

    def test_stage_hermes_source_extracts_verified_runtime_modules_only(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            tar_path = root / "good.tar.gz"
            with tarfile.open(tar_path, "w:gz") as tf:
                for name, content in [
                    ("hermes-abc/run_agent.py", b"# agent\n"),
                    ("hermes-abc/hermes_cli/__init__.py", b""),
                    ("hermes-abc/hermes_cli/web_server.py", b"# web\n"),
                    ("hermes-abc/tests/test_big.py", b"# excluded test\n"),
                    ("hermes-abc/docs/readme.md", b"# excluded doc\n"),
                ]:
                    ti = tarfile.TarInfo(name=name)
                    ti.size = len(content)
                    tf.addfile(ti, io.BytesIO(content))

            real_sha = hashlib.sha256(tar_path.read_bytes()).hexdigest()
            commit = "b" * 40
            lock_path = root / "hermes.lock.json"
            lock_path.write_text(json.dumps({
                "schema": 1,
                "repository": "https://github.com/NousResearch/hermes-agent",
                "release_tag": "v0.23.6",
                "commit": commit,
                "archive_url": f"https://codeload.github.com/NousResearch/hermes-agent/tar.gz/{commit}",
                "archive_sha256": real_sha,
                "license": "MIT",
                "target_python": "3.14",
            }))
            dest = root / "staged"
            count = probe_lock.stage_hermes_source(tar_path, lock_path, dest)
            self.assertEqual(count, 3)
            self.assertTrue((dest / "run_agent.py").is_file())
            self.assertTrue((dest / "hermes_cli" / "web_server.py").is_file())
            self.assertFalse((dest / "tests").exists())
            self.assertFalse((dest / "docs").exists())

    def test_bundle_hermes_worktree_excludes_tests_and_binaries(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src = root / "hermes"
            (src / "hermes_platform").mkdir(parents=True)
            (src / "tests").mkdir(parents=True)
            (src / "run_agent.py").write_text("# agent\n", encoding="utf-8")
            (src / "hermes_platform" / "mobile_runtime.py").write_text("# mobile\n", encoding="utf-8")
            (src / "hermes_platform" / "bad.so").write_bytes(b"\x7fELF")
            (src / "tests" / "test_x.py").write_text("# test\n", encoding="utf-8")

            archive = root / "out" / "hermes-mobile-runtime.tar.gz"
            manifest = probe_lock.bundle_hermes_worktree(
                src, archive, commit="c" * 40, branch="mobile-runtime/android-portability"
            )
            self.assertEqual(manifest["file_count"], 2)
            self.assertEqual(len(str(manifest["archive_sha256"])), 64)
            with tarfile.open(archive, "r:gz") as tf:
                names = sorted(tf.getnames())
            self.assertEqual(names, ["hermes_platform/mobile_runtime.py", "run_agent.py"])

    def test_bundle_hermes_worktree_ships_core_locale_catalogs(self) -> None:
        """agent.i18n.t() reads <source>/locales/<lang>.yaml; without it every label is its raw key."""
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src = root / "hermes"
            (src / "locales" / "nested").mkdir(parents=True)
            (src / "run_agent.py").write_text("# agent\n", encoding="utf-8")
            for name in ("en.yaml", "zh-hant.yaml", "en.tui.yaml", "_keys.tui.json", "nested/en.yaml", "README.md"):
                (src / "locales" / name).write_text("x: y\n", encoding="utf-8")

            archive = root / "out" / "hermes-mobile-runtime.tgz"
            probe_lock.bundle_hermes_worktree(src, archive, commit="c" * 40)
            with tarfile.open(archive, "r:gz") as tf:
                names = sorted(tf.getnames())
            self.assertEqual(names, ["locales/en.yaml", "locales/zh-hant.yaml", "run_agent.py"])


if __name__ == "__main__":
    unittest.main()
