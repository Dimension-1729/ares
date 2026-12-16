"""Build a reviewed Hermes commit for the next iOS app release (no downloads).

Output is a new cache overlay: existing native/wheel inputs are read-only
symlinks, Hermes archive is newly generated from an exact committed tree. Only
the iOS pin and Swift provenance change with --update-pins; Android is untouched.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re
from tools.local_runtime.runtime_archive import build_runtime_archive
from tools.local_runtime.ios.prepare_ios_local_runtime import REPO_ROOT


def update_ios_pins(built: dict, root: Path = REPO_ROOT) -> None:
    lock_path = root / "ios/local-runtime/runtime-artifacts.lock.json"
    lock = json.loads(lock_path.read_text())
    fork = lock["hermes_fork"]
    for source, target in (("commit", "fork_commit"), ("branch", "fork_branch"),
                           ("archive_name", "archive_name"), ("archive_bytes", "archive_bytes"),
                           ("archive_sha256", "archive_sha256"), ("file_count", "file_count"),
                           ("bundled_plugins", "bundled_plugins")):
        fork[target] = built[source]
    lock_path.write_text(json.dumps(lock, indent=2) + "\n")
    catalog = root / "ios/Runner/LocalRuntime/AresLocalRuntimeContract.swift"
    text = catalog.read_text()
    for field, value in (("hermesForkCommit", built["commit"]), ("hermesForkBranch", built["branch"])):
        text, count = re.subn(rf'(static let {field} = )"[^"\n]+"', lambda m: m[1] + json.dumps(value), text)
        if count != 1:
            raise ValueError(f"Expected exactly one {field} provenance constant")
    catalog.write_text(text)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fork-repo", required=True, type=Path)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--branch", default="feat/ares-mobile-full")
    parser.add_argument("--native-cache", required=True, type=Path)
    parser.add_argument("--output-cache", required=True, type=Path)
    parser.add_argument("--update-pins", action="store_true")
    args = parser.parse_args()
    if args.output_cache.exists():
        raise ValueError("Output cache must be new; never overwrite a shared cache")
    args.output_cache.mkdir(parents=True)
    for name in ("python", "downloads", "llama", "wheels"):
        source = (args.native_cache / name).resolve(strict=True)
        (args.output_cache / name).symlink_to(source, target_is_directory=True)
    # iOS uses only fixed built-in tools; Android phone plugins are not installed.
    built = build_runtime_archive(args.fork_repo, args.commit, args.output_cache / "hermes",
                                  branch=args.branch, plugins=())
    if args.update_pins:
        update_ios_pins(built)
    print(json.dumps(built, indent=2))


if __name__ == "__main__":
    main()
