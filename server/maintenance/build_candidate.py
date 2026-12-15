#!/usr/bin/env python3
"""Build the private, incremental delta-only maintenance candidate. No network or publication.

Supports the reviewed incremental successor over an existing 750 checkout carrying the
authenticated 564 overlay (9133acad...). Requires an exact validated literal target SHA
matching the donor repository HEAD; arbitrary refs, branches, or unreviewed drift refuse.

The full-source publisher and its Google client-default audit are not modified.
"""

import argparse
import ast
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess
import zlib

CHECKOUT_BASE = "750c82d8c6ea29fe0d431cd71d4baef86692eb64"
BASE = CHECKOUT_BASE
FILE_BASELINE_SOURCE = "564bda68b45727d59f9aff3aab05787b59f43994"
PRIOR_SOURCE = FILE_BASELINE_SOURCE
PRIOR_PAYLOAD_SHA256 = (
    "9133acad2d22a08d6eb438c6b4e4ce87fdc3e5d3548d9c1cffb70054791b0a1c"
)
PRIOR_TARGET_ANCESTOR = "7ea0a0119ba4102da3e38a081320c6c21e54ebab"
# Reviewed streamed-attachment successor over 7ea0a011: preserves all 14 prior
# worker-link files unchanged and adds 256 MiB disk-streamed kanban attachment
# upload & completion artifact staging (25 MiB in-memory cap preserved), with
# cancel-safe file handle ownership, bounded per-event parsing/flushes, and
# full multipart completion checks in attachment_stream.py.
TARGET = "3495ad50f2a15193cc81de0ad2e77ff4ead62062"
EXPECTED_PAYLOAD_SHA256 = (
    "b6ecd3bf7daaa6e6be92c014b9f49b7be60a7b89e0d027e97ab76587ce8555f6"
)
OPERATOR_READINESS_SHA256 = (
    "eca144ff452fd5c10d7f0c262b432c3888feb312fdf7ab68f757daee1b84305e"
)

PRIOR_PATHS = (
    "gateway/hosted_room_discussion.py",
    "gateway/hosted_rooms.py",
    "gateway/kanban_watchers_notifier.py",
    "gateway/room_work/__init__.py",
    "gateway/room_work/admission.py",
    "gateway/room_work/context.py",
    "gateway/room_work/notifications.py",
    "gateway/room_work/policy.py",
    "gateway/session_group_controls.py",
    "gateway/session_hosted_service.py",
    "gateway/session_ingress.py",
    "hermes_cli/kanban_db.py",
    "hermes_cli/kanban_db_graph.py",
    "hermes_cli/kanban_db_notify.py",
    "session_rules/hosted_rooms.py",
    "tools/kanban_tools.py",
    "tui_gateway/hosted_room_service.py",
)

DELTA_PATHS = (
    "gateway/hosted_room_context.py",
    "gateway/hosted_room_kanban_workers.py",
    "gateway/hosted_room_observation.py",
    "gateway/hosted_rooms.py",
    "gateway/session_controls.py",
    "gateway/session_group_controls.py",
    "gateway/session_hosted_rpc.py",
    "gateway/session_kanban.py",
    "hermes_cli/kanban_db.py",
    "hermes_cli/kanban_source_provenance.py",
    "plugins/kanban/dashboard/attachment_stream.py",
    "plugins/kanban/dashboard/plugin_api.py",
    "session_rules/hosted_rooms.py",
    "tools/kanban_tools.py",
    "tui_gateway/contracts/groups_bot_relay.py",
    "tui_gateway/hosted_room_driver.py",
    "tui_gateway/hosted_room_service.py",
)

PATHS = DELTA_PATHS
ALLOWED_PATHS = tuple(sorted(set(PRIOR_PATHS) | set(DELTA_PATHS)))

NON_RUNTIME_DIFF_PREFIXES = (
    "tests/",
    "apps/docs/",
    "apps/shared/src/gateway-contract.",
    "scripts/",
)

FORBIDDEN_PROTECTED_BASENAMES = frozenset(
    ("config.yaml", ".env", "profile.yaml", "SOUL.md")
)
FORBIDDEN_PROTECTED_PATHS = frozenset(("hermes_cli/auth.py",))
FORBIDDEN_PROTECTED_PREFIXES = ("profiles/", "history/")

PRIOR_NOTICE = (
    "Delta-only Hermes Agent source. Copyright (c) 2025 Nous Research. "
    "MIT; Google credential/fork exception retained in LICENSE. "
    "No OAuth client component or credentials are included. "
    "Private review candidate; not published."
)

FEATURES = (
    "kanban_completion_handoff_v1",
    "member_session_navigation_v1",
    "room_kanban_provenance_v1",
    "discussion_observation_v1",
)

SHA40_RE = re.compile(r"^[0-9a-f]{40}$")
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def _validate_rel_path(path):
    if (
        not isinstance(path, str)
        or not path
        or path.startswith("/")
        or "\\" in path
        or ".." in Path(path).parts
        or Path(path).name in FORBIDDEN_PROTECTED_BASENAMES
        or path in FORBIDDEN_PROTECTED_PATHS
        or any(path.startswith(prefix) for prefix in FORBIDDEN_PROTECTED_PREFIXES)
    ):
        raise ValueError(f"unsafe_or_protected_path:{path}")


def _git(repo, *args):
    result = subprocess.run(
        ["git", "-C", str(repo), *args], capture_output=True
    )
    if result.returncode != 0:
        raise ValueError(f"git_command_failed:{args[0]}")
    return result.stdout


def _read_blob(repo, ref, path):
    result = subprocess.run(
        ["git", "-C", str(repo), "show", f"{ref}:{path}"], capture_output=True
    )
    return result.stdout if result.returncode == 0 else None


def _audit_google_markers(data):
    # Separate, intentionally conservative delta audit. Never remove this check
    # to accommodate a future baseline; review a new candidate.
    lowered = data.lower()
    if any(
        token in lowered
        for token in (
            b"apps.googleusercontent.com",
            b"gocsp-",
            b"google-ai-ultra",
        )
    ):
        raise ValueError("google_client_or_provider_component_in_delta")


def _verify_commit(repo, sha, label):
    if not isinstance(sha, str) or not SHA40_RE.fullmatch(sha):
        raise ValueError(f"invalid_literal_sha:{label}")
    resolved = _git(repo, "rev-parse", "--verify", f"{sha}^{{commit}}").decode().strip()
    if resolved != sha:
        raise ValueError(f"commit_mismatch:{label}")


def _verify_prior_overlay(baseline_core):
    _verify_commit(baseline_core, CHECKOUT_BASE, "checkout_base")
    _verify_commit(baseline_core, PRIOR_SOURCE, "prior_source")
    prior_manifest_files = {}
    prior_overlay_files = {}
    for path in PRIOR_PATHS:
        _validate_rel_path(path)
        old_750 = _read_blob(baseline_core, CHECKOUT_BASE, path)
        new_564 = _read_blob(baseline_core, PRIOR_SOURCE, path)
        if new_564 is None or old_750 == new_564:
            raise ValueError(f"invalid_prior_overlay_file:{path}")
        old_digest = hashlib.sha256(old_750).hexdigest() if old_750 is not None else None
        new_digest = hashlib.sha256(new_564).hexdigest()
        prior_manifest_files[path] = {
            "old": old_digest,
            "new": new_digest,
            "bytes": base64.b64encode(new_564).decode(),
        }
        prior_overlay_files[path] = {
            "checkout_old": old_digest,
            "expected": new_digest,
        }
    prior_license = _read_blob(baseline_core, PRIOR_SOURCE, "LICENSE")
    if (
        prior_license is None
        or not prior_license.startswith(b"MIT License\n")
        or b"Third-Party Credentials and Fork Notice" not in prior_license
    ):
        raise ValueError("unreviewed_prior_license")
    reconstructed = {
        "schema": 1,
        "base": CHECKOUT_BASE,
        "source": PRIOR_SOURCE,
        "feature": "kanban_completion_handoff_v1",
        "files": prior_manifest_files,
        "license": prior_license.decode(),
        "notice": PRIOR_NOTICE,
    }
    if hashlib.sha256(canonical(reconstructed)).hexdigest() != PRIOR_PAYLOAD_SHA256:
        raise ValueError("prior_payload_sha256_mismatch")
    return prior_overlay_files


def _is_hex64(value):
    return isinstance(value, str) and bool(HEX64_RE.fullmatch(value))


def _extract_reused_payload(existing_runner_path, target_sha):
    source_text = Path(existing_runner_path).read_text()
    tree = ast.parse(source_text, filename=str(existing_runner_path))
    extracted = {}
    for node in tree.body:
        if (
            isinstance(node, ast.Assign)
            and len(node.targets) == 1
            and isinstance(node.targets[0], ast.Name)
            and node.targets[0].id in ("PAYLOAD_B64", "PAYLOAD_SHA256")
            and isinstance(node.value, ast.Constant)
            and isinstance(node.value.value, str)
        ):
            extracted[node.targets[0].id] = node.value.value
    payload_b64 = extracted.get("PAYLOAD_B64")
    declared_sha = extracted.get("PAYLOAD_SHA256")
    if not isinstance(payload_b64, str) or not isinstance(declared_sha, str):
        raise ValueError("reused_runner_missing_payload")
    payload = zlib.decompress(base64.b64decode(payload_b64, validate=True))
    digest = hashlib.sha256(payload).hexdigest()
    if digest != EXPECTED_PAYLOAD_SHA256 or declared_sha != EXPECTED_PAYLOAD_SHA256:
        raise ValueError("reused_payload_sha256_mismatch")
    manifest = json.loads(payload)
    if (
        not isinstance(manifest, dict)
        or manifest.get("schema") != 2
        or manifest.get("base") != CHECKOUT_BASE
        or manifest.get("checkout_base") != CHECKOUT_BASE
        or manifest.get("file_baseline_source") != FILE_BASELINE_SOURCE
        or manifest.get("source") != target_sha
        or manifest.get("feature") != "kanban_completion_handoff_v1"
        or manifest.get("features") != list(FEATURES)
        or manifest.get("notice") != PRIOR_NOTICE
    ):
        raise ValueError("reused_manifest_header_mismatch")
    license_text = manifest.get("license")
    if (
        not isinstance(license_text, str)
        or not license_text.startswith("MIT License\n")
        or "Third-Party Credentials and Fork Notice" not in license_text
    ):
        raise ValueError("unreviewed_license")
    prior = manifest.get("prior_overlay")
    if (
        not isinstance(prior, dict)
        or prior.get("checkout_base") != CHECKOUT_BASE
        or prior.get("source") != PRIOR_SOURCE
        or prior.get("payload_sha256") != PRIOR_PAYLOAD_SHA256
        or not isinstance(prior.get("files"), dict)
        or set(prior["files"]) != set(PRIOR_PATHS)
    ):
        raise ValueError("reused_prior_overlay_mismatch")
    for path, meta in prior["files"].items():
        _validate_rel_path(path)
        if (
            not isinstance(meta, dict)
            or not _is_hex64(meta.get("expected"))
            or (meta.get("checkout_old") is not None and not _is_hex64(meta.get("checkout_old")))
            or meta.get("checkout_old") == meta.get("expected")
        ):
            raise ValueError(f"reused_prior_overlay_entry_invalid:{path}")
    files = manifest.get("files")
    if not isinstance(files, dict) or set(files) != set(DELTA_PATHS):
        raise ValueError("reused_delta_paths_mismatch")
    for path, entry in files.items():
        _validate_rel_path(path)
        if (
            not isinstance(entry, dict)
            or not _is_hex64(entry.get("new"))
            or (entry.get("old") is not None and not _is_hex64(entry.get("old")))
            or entry.get("old") == entry.get("new")
            or not isinstance(entry.get("bytes"), str)
        ):
            raise ValueError(f"reused_delta_entry_invalid:{path}")
        if path in prior["files"] and entry["old"] != prior["files"][path]["expected"]:
            raise ValueError(f"prior_overlay_preimage_mismatch:{path}")
        raw = base64.b64decode(entry["bytes"], validate=True)
        _audit_google_markers(raw)
        if hashlib.sha256(raw).hexdigest() != entry["new"]:
            raise ValueError(f"reused_delta_digest_mismatch:{path}")
    if canonical(manifest) != payload:
        raise ValueError("reused_payload_noncanonical")
    return manifest, payload, license_text.encode()


def _emit_candidate(manifest, payload, license_bytes, output, *, target_sha):
    digest = hashlib.sha256(payload).hexdigest()
    prior_overlay_files = manifest["prior_overlay"]["files"]
    files = manifest["files"]

    runner_source = Path(__file__).with_name("runner.py").read_text()
    lifecycle_source = Path(__file__).with_name("lifecycle.py").read_text()
    operator_readiness_bytes = Path(__file__).with_name(
        "operator_readiness.py"
    ).read_bytes()
    if hashlib.sha256(operator_readiness_bytes).hexdigest() != OPERATOR_READINESS_SHA256:
        raise ValueError("operator_readiness_sha256_mismatch")
    for required_const in (
        f'CHECKOUT_BASE = "{CHECKOUT_BASE}"',
        f'FILE_BASELINE_SOURCE = "{FILE_BASELINE_SOURCE}"',
        f'PRIOR_PAYLOAD_SHA256 = "{PRIOR_PAYLOAD_SHA256}"',
        f'SOURCE = "{target_sha}"',
    ):
        if required_const not in runner_source:
            raise ValueError(f"runner_constant_mismatch:{required_const}")

    payload_b64 = base64.b64encode(zlib.compress(payload, 9)).decode()
    op_readiness_b64 = base64.b64encode(
        zlib.compress(operator_readiness_bytes, 9)
    ).decode()
    skeleton = runner_source.replace(
        "from lifecycle import Lifecycle, PROCESS_PROBE", lifecycle_source, 1
    )
    has_self_skeleton = "_SELF_SKELETON_B64 = None" in skeleton
    skeleton_b64 = (
        base64.b64encode(zlib.compress(skeleton.encode(), 9)).decode()
        if has_self_skeleton
        else None
    )

    runner = (
        skeleton.replace("PAYLOAD_B64 = None", "PAYLOAD_B64 = " + repr(payload_b64), 1)
        .replace("PAYLOAD_SHA256 = None", "PAYLOAD_SHA256 = " + repr(digest), 1)
        .replace(
            "OPERATOR_READINESS_B64 = None",
            "OPERATOR_READINESS_B64 = " + repr(op_readiness_b64),
            1,
        )
        .replace(
            "OPERATOR_READINESS_SHA256 = None",
            "OPERATOR_READINESS_SHA256 = " + repr(OPERATOR_READINESS_SHA256),
            1,
        )
    )
    if has_self_skeleton:
        runner = runner.replace(
            "_SELF_SKELETON_B64 = None",
            "_SELF_SKELETON_B64 = " + repr(skeleton_b64),
            1,
        )
        reconstructed = (
            zlib.decompress(base64.b64decode(skeleton_b64))
            .decode()
            .replace("PAYLOAD_B64 = None", "PAYLOAD_B64 = " + repr(payload_b64), 1)
            .replace("PAYLOAD_SHA256 = None", "PAYLOAD_SHA256 = " + repr(digest), 1)
            .replace(
                "OPERATOR_READINESS_B64 = None",
                "OPERATOR_READINESS_B64 = " + repr(op_readiness_b64),
                1,
            )
            .replace(
                "OPERATOR_READINESS_SHA256 = None",
                "OPERATOR_READINESS_SHA256 = " + repr(OPERATOR_READINESS_SHA256),
                1,
            )
            .replace(
                "_SELF_SKELETON_B64 = None",
                "_SELF_SKELETON_B64 = " + repr(skeleton_b64),
                1,
            )
        )
        if reconstructed != runner:
            raise ValueError("self_skeleton_reconstruction_mismatch")
    if "'''" in runner:
        raise ValueError("runner_contains_triple_single_quotes")
    runner_sha256 = hashlib.sha256(runner.encode()).hexdigest()

    output.mkdir(parents=True, exist_ok=False)
    (output / "manifest.json").write_bytes(payload)
    (output / "maintenance.py").write_text(runner)
    (output / "LICENSE").write_bytes(license_bytes)
    (output / "NOTICE").write_text(manifest["notice"] + "\n")

    source_manifest = {
        "schema": 2,
        "base": CHECKOUT_BASE,
        "checkout_base": CHECKOUT_BASE,
        "file_baseline_source": FILE_BASELINE_SOURCE,
        "source": target_sha,
        "payload_sha256": digest,
        "runner_sha256": runner_sha256,
        "published": False,
        "features": list(FEATURES),
        "prior_overlay": {
            "checkout_base": CHECKOUT_BASE,
            "source": PRIOR_SOURCE,
            "payload_sha256": PRIOR_PAYLOAD_SHA256,
            "files": {
                path: prior_overlay_files[path] for path in sorted(prior_overlay_files)
            },
        },
        "files": {
            path: {"old": files[path]["old"], "new": files[path]["new"]}
            for path in sorted(files)
        },
    }
    (output / "source-manifest.json").write_text(
        json.dumps(source_manifest, indent=2) + "\n"
    )

    result = {
        "base": CHECKOUT_BASE,
        "checkout_base": CHECKOUT_BASE,
        "file_baseline_source": FILE_BASELINE_SOURCE,
        "files": len(files),
        "payload_sha256": digest,
        "prior_files": len(prior_overlay_files),
        "prior_payload_sha256": PRIOR_PAYLOAD_SHA256,
        "prior_source": PRIOR_SOURCE,
        "published": False,
        "runner_sha256": runner_sha256,
        "source": target_sha,
        "union_files": len(ALLOWED_PATHS),
    }
    (output / "receipt.json").write_bytes(canonical(result))
    print(json.dumps(result, indent=2))
    return result


def build(core=None, output=None, *, baseline_core=None, target_sha=TARGET, reuse_payload_from=None):
    if output is None:
        raise ValueError("missing_output")
    if not isinstance(target_sha, str) or not SHA40_RE.fullmatch(target_sha):
        raise ValueError("invalid_target_sha_literal")
    if target_sha != TARGET:
        raise ValueError("unreviewed_target_sha")
    if reuse_payload_from is not None:
        if core is not None:
            raise ValueError("mutually_exclusive_core_and_reuse_payload")
        manifest, payload, license_bytes = _extract_reused_payload(
            reuse_payload_from, target_sha
        )
        return _emit_candidate(
            manifest, payload, license_bytes, Path(output), target_sha=target_sha
        )
    if core is None:
        raise ValueError("missing_core_or_reuse_payload")

    target_repo = Path(core)
    baseline_repo = Path(baseline_core) if baseline_core is not None else target_repo

    donor_head = _git(target_repo, "rev-parse", "--verify", "HEAD").decode().strip()
    if donor_head != target_sha:
        raise ValueError("donor_head_mismatch")
    _verify_commit(target_repo, target_sha, "target")
    _verify_commit(target_repo, FILE_BASELINE_SOURCE, "file_baseline_source")
    _verify_commit(target_repo, PRIOR_TARGET_ANCESTOR, "prior_target_ancestor")

    # Confirm the reviewed target descends from the reviewed 564 file baseline
    # and the reviewed 7ea worker-link target.
    for ancestor_sha, err in (
        (FILE_BASELINE_SOURCE, "target_not_descended_from_file_baseline"),
        (PRIOR_TARGET_ANCESTOR, "target_not_descended_from_prior_target"),
    ):
        ancestor = subprocess.run(
            [
                "git",
                "-C",
                str(target_repo),
                "merge-base",
                "--is-ancestor",
                ancestor_sha,
                target_sha,
            ],
            capture_output=True,
        )
        if ancestor.returncode != 0:
            raise ValueError(err)

    # Fail closed if any unreviewed runtime file changed between 564 and target.
    changed_paths = [
        line
        for line in _git(
            target_repo, "diff", "--name-only", FILE_BASELINE_SOURCE, target_sha
        )
        .decode()
        .splitlines()
        if line
    ]
    unreviewed_runtime = [
        path
        for path in changed_paths
        if path not in DELTA_PATHS
        and not any(path.startswith(prefix) for prefix in NON_RUNTIME_DIFF_PREFIXES)
    ]
    if unreviewed_runtime:
        raise ValueError(
            "unreviewed_runtime_diff_paths:" + ",".join(sorted(unreviewed_runtime))
        )

    prior_overlay_files = _verify_prior_overlay(baseline_repo)

    # Confirm every unchanged prior-17 file is byte-identical between 564 and target.
    for path in sorted(set(PRIOR_PATHS) - set(DELTA_PATHS)):
        old_564 = _read_blob(baseline_repo, FILE_BASELINE_SOURCE, path)
        new_target = _read_blob(target_repo, target_sha, path)
        if old_564 is None or new_target is None or old_564 != new_target:
            raise ValueError(f"unchanged_prior_file_drifted:{path}")

    files = {}
    for path in DELTA_PATHS:
        _validate_rel_path(path)
        old = _read_blob(baseline_repo, FILE_BASELINE_SOURCE, path)
        target_old = _read_blob(target_repo, FILE_BASELINE_SOURCE, path)
        if old != target_old:
            raise ValueError(f"baseline_source_mismatch:{path}")
        new = _read_blob(target_repo, target_sha, path)
        if new is None or old == new:
            raise ValueError(f"missing_or_unchanged_allowlisted_file:{path}")
        _audit_google_markers(new)
        old_digest = hashlib.sha256(old).hexdigest() if old is not None else None
        if path in prior_overlay_files:
            if old_digest != prior_overlay_files[path]["expected"]:
                raise ValueError(f"prior_overlay_preimage_mismatch:{path}")
        else:
            # New target path outside prior-17 must be identical in 750 and 564.
            old_750 = _read_blob(baseline_repo, CHECKOUT_BASE, path)
            if old_750 != old:
                raise ValueError(f"unexpected_non_prior_baseline_diff:{path}")
        files[path] = {
            "old": old_digest,
            "new": hashlib.sha256(new).hexdigest(),
            "bytes": base64.b64encode(new).decode(),
        }

    license_bytes = _read_blob(target_repo, target_sha, "LICENSE")
    if (
        license_bytes is None
        or not license_bytes.startswith(b"MIT License\n")
        or b"Third-Party Credentials and Fork Notice" not in license_bytes
    ):
        raise ValueError("unreviewed_license")

    manifest = {
        "schema": 2,
        "base": CHECKOUT_BASE,
        "checkout_base": CHECKOUT_BASE,
        "file_baseline_source": FILE_BASELINE_SOURCE,
        "source": target_sha,
        "feature": "kanban_completion_handoff_v1",
        "features": list(FEATURES),
        "prior_overlay": {
            "checkout_base": CHECKOUT_BASE,
            "source": PRIOR_SOURCE,
            "payload_sha256": PRIOR_PAYLOAD_SHA256,
            "files": prior_overlay_files,
        },
        "files": files,
        "license": license_bytes.decode(),
        "notice": PRIOR_NOTICE,
    }
    payload = canonical(manifest)
    return _emit_candidate(
        manifest, payload, license_bytes, Path(output), target_sha=target_sha
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--core",
        type=Path,
        default=None,
        help="Read-only target donor repository whose HEAD must equal --target-sha.",
    )
    parser.add_argument(
        "--reuse-payload-from",
        type=Path,
        default=None,
        help="Extract and verify the pinned Core payload from an existing embedded-runner.py instead of reading a donor Git checkout.",
    )
    parser.add_argument(
        "--baseline-core",
        type=Path,
        default=None,
        help="Optional separate read-only repository holding 750/564 Git objects.",
    )
    parser.add_argument(
        "--target-sha",
        default=TARGET,
        help="Exact 40-hex literal reviewed target SHA (must match pinned TARGET and donor HEAD).",
    )
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    build(
        args.core,
        args.output,
        baseline_core=args.baseline_core,
        target_sha=args.target_sha,
        reuse_payload_from=args.reuse_payload_from,
    )
