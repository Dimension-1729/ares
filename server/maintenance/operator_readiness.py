#!/usr/bin/env python3
"""Read-only operator-plan readiness preview before optional standalone Voice stop.

This module is strictly an operator-plan preview, NOT canonical maintenance
admission. It never stops, drains, cancels, restarts, updates, or writes any
service, lock, profile, config, environment, or maintenance store file.

Production pinned ``runner.stage`` and its original full consumer/source/busy
guards MUST still execute unchanged after any separately operator-approved
standalone Voice stop.

Documented human-operator defaults (never invoked by offline tests):
- ``--home`` defaults to ``~/.hermes``
- ``--core`` defaults to ``<home>/hermes-agent``
- ``--runner`` defaults to sibling ``runner.py`` (or callers may pass pinned
  ``embedded-runner.py``)
- ``--allow-standalone-profile`` defaults to OFF (``None``); only explicit
  ``voice`` opt-in is supported.
"""

from __future__ import annotations

import argparse
import fcntl
import importlib.util
import json
import os
from pathlib import Path
import stat
import sys
from typing import Any

HERE = Path(__file__).resolve().parent
ALLOWED_STANDALONE_PROFILE = "voice"
REQUIRED_RUNNER_ATTRS = (
    "BASE",
    "Lifecycle",
    "PROCESS_PROBE",
    "Refused",
    "command",
    "digest",
    "lifecycle",
    "owned",
    "read",
    "require",
)

# Read-only native verification for a single explicitly designated standalone
# 'voice' profile gateway. Uses only real baseline-750 gateway.status contracts
# plus kernel psutil inspection. NEVER returns raw argv, env, markers, config,
# prompts, or conversation/work IDs.
VOICE_PROBE = r"""
import json, os, sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import psutil
from gateway.status import (
    command_line_names_hermes_home,
    get_process_start_time,
    get_running_pid,
    looks_like_gateway_runtime_command_line,
    profile_flag_value,
    runtime_status_is_stale,
)

core = Path(sys.argv[1])
voice_home = Path(sys.argv[2])
expected_pid = int(sys.argv[3])
expected_birth = int(sys.argv[4])

def source(argv):
    exact = {
        str(core / 'venv/bin/hermes'),
        str(core / '.hermes/bin/hermes'),
        str(core / 'hermes_cli/main.py'),
        str(core / 'gateway/run.py'),
    }
    needle = "sys.path.insert(0, " + repr(str(core)) + ")"
    return any(a in exact or needle in a for a in argv)

out = {
    'alive': False,
    'pid': expected_pid,
    'uid': None,
    'same_uid': False,
    'birth': None,
    'birth_matches': False,
    'native_owned': False,
    'source_matches': False,
    'gateway_cmdline_matches': False,
    'profile_cmdline_matches': False,
    'state_present': False,
    'state_valid': True,
    'state_pid_matches': None,
    'state_birth_matches': None,
    'state_home_matches': None,
    'state': None,
    'code_sha': None,
    'fresh': None,
    'active_agents': None,
    'active_work_count': None,
}

if expected_pid > 1 and psutil.pid_exists(expected_pid):
    try:
        birth = get_process_start_time(expected_pid)
        p = psutil.Process(expected_pid)
        if birth is not None and p.status() != psutil.STATUS_ZOMBIE:
            uids = p.uids()
            uid = uids.real
            same_uid = uid == os.getuid() and uids.effective == os.getuid()
            argv = None
            if same_uid:
                try:
                    raw = p.cmdline()
                    if isinstance(raw, list) and raw and all(isinstance(a, str) for a in raw):
                        argv = raw
                except Exception:
                    argv = None
            after_uids = p.uids()
            after_birth = get_process_start_time(expected_pid)
            stable = (
                p.is_running()
                and p.status() != psutil.STATUS_ZOMBIE
                and after_uids.real == uid
                and after_uids.effective == uids.effective
                and after_birth == birth
            )
            if stable:
                out['alive'] = True
                out['uid'] = uid
                out['same_uid'] = same_uid
                out['birth'] = birth
                out['birth_matches'] = (birth == expected_birth)
                if same_uid and birth == expected_birth and argv is not None:
                    cmd = ' '.join(argv)
                    home_lc = str(voice_home).lower().replace('\\', '/').rstrip('/')
                    cmd_lc = cmd.lower().replace('\\', '/')
                    out['source_matches'] = source(argv)
                    out['gateway_cmdline_matches'] = bool(
                        looks_like_gateway_runtime_command_line(cmd)
                    )
                    out['profile_cmdline_matches'] = (
                        profile_flag_value(cmd) == 'voice'
                        or command_line_names_hermes_home(cmd_lc, home_lc)
                    )
                    native_pid = get_running_pid(
                        voice_home / 'gateway.pid', cleanup_stale=False
                    )
                    out['native_owned'] = (
                        native_pid == expected_pid
                        and get_process_start_time(expected_pid) == birth
                    )
    except Exception:
        pass

state_path = voice_home / 'gateway_state.json'
if state_path.exists() or state_path.is_symlink():
    out['state_present'] = True
    if state_path.is_symlink():
        out['state_valid'] = False
    else:
        try:
            record = json.loads(state_path.read_text())
            if not isinstance(record, dict):
                out['state_valid'] = False
            else:
                out['state_pid_matches'] = (record.get('pid') == expected_pid)
                out['state_birth_matches'] = (record.get('start_time') == expected_birth)
                out['state_home_matches'] = (record.get('hermes_home') == str(voice_home))
                if out['state_pid_matches'] and out['state_birth_matches']:
                    out['state'] = record.get('gateway_state')
                    out['code_sha'] = record.get('code_sha')
                    out['fresh'] = not runtime_status_is_stale(record)
                    out['active_agents'] = record.get('active_agents')
                    out['active_work_count'] = (
                        len(record['active_work'])
                        if isinstance(record.get('active_work'), list)
                        else 0
                        if 'active_work' in record
                        and record['active_work'] is None
                        and record.get('active_agents') == 0
                        else None
                    )
        except Exception:
            out['state_valid'] = False

print(json.dumps(out))
"""


def _is_nonneg_int(value: Any) -> bool:
    return type(value) is int and value >= 0


def _is_pid_int(value: Any) -> bool:
    return type(value) is int and value > 1


def _argv_matches_core_source(argv: Any, core: Path) -> bool:
    if not isinstance(argv, list) or not argv or not all(isinstance(a, str) for a in argv):
        return False
    exact = {
        str(core / "venv/bin/hermes"),
        str(core / ".hermes/bin/hermes"),
        str(core / "hermes_cli/main.py"),
        str(core / "gateway/run.py"),
    }
    needle = "sys.path.insert(0, " + repr(str(core)) + ")"
    return any(a in exact or needle in a for a in argv)


def _add_reason(reasons: list[str], code: str) -> None:
    if code and code not in reasons:
        reasons.append(code)


def _import_default_runner():
    saved = list(sys.path)
    try:
        if str(HERE) not in sys.path:
            sys.path.insert(0, str(HERE))
        import runner as runner_mod  # type: ignore
        import lifecycle as lifecycle_mod  # type: ignore

        return runner_mod, lifecycle_mod
    finally:
        sys.path[:] = saved


def _load_runner_module(runner_path: Path | str | None):
    default_runner, default_lifecycle = _import_default_runner()
    if runner_path is None:
        default_file = Path(default_runner.__file__).resolve()
        sha = default_runner.digest(default_runner.read(default_file))
        return default_runner, default_lifecycle.PROCESS_PROBE, str(default_file), sha

    path = Path(runner_path)
    if not path.is_absolute():
        path = Path(os.path.abspath(path))
    raw = default_runner.read(path)
    sha = default_runner.digest(raw)
    module_name = f"_ares_readonly_runner_{sha[:16]}"
    saved = list(sys.path)
    try:
        parent = str(path.parent)
        if parent not in sys.path:
            sys.path.insert(0, parent)
        spec = importlib.util.spec_from_file_location(module_name, path)
        if spec is None or spec.loader is None:
            raise default_runner.Refused("invalid_runner")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
    finally:
        sys.path[:] = saved

    process_probe = getattr(mod, "PROCESS_PROBE", None)
    if process_probe is None:
        lifecycle_cls = getattr(mod, "Lifecycle", None)
        lifecycle_mod = sys.modules.get(getattr(lifecycle_cls, "__module__", ""))
        process_probe = getattr(lifecycle_mod, "PROCESS_PROBE", None)
    if process_probe is None:
        raise default_runner.Refused("invalid_runner")
    for attr in REQUIRED_RUNNER_ATTRS:
        if attr == "PROCESS_PROBE":
            continue
        if not hasattr(mod, attr):
            raise default_runner.Refused("invalid_runner")
    return mod, process_probe, str(path), sha


def _probe_lock_readonly(lock_path: Path, runner_mod) -> tuple[bool, dict[str, Any] | None, str | None]:
    """Read-only flock probe on a strictly owned regular non-symlink lock file.

    Returns ``(held, record_or_none, error_code_or_none)``.
    Opens with ``O_RDONLY | O_NOFOLLOW | O_NONBLOCK`` so no write or creation can occur.
    """
    try:
        before = runner_mod.owned(lock_path)
    except runner_mod.Refused as err:
        return False, None, str(err)
    except OSError:
        return False, None, "inaccessible_lock"

    try:
        fd = os.open(lock_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError:
        return False, None, "inaccessible_lock"

    try:
        current = os.fstat(fd)
        if (current.st_dev, current.st_ino) != (before.st_dev, before.st_ino):
            return False, None, "path_changed"
        if not stat.S_ISREG(current.st_mode):
            return False, None, "wrong_file_type"
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            held = False
        except BlockingIOError:
            held = True
        except OSError:
            return False, None, "ambiguous_profile_lock"
    finally:
        os.close(fd)

    if not held:
        return False, None, None

    try:
        raw = runner_mod.read(lock_path)
    except runner_mod.Refused as err:
        return True, None, str(err)
    except OSError:
        return True, None, "inaccessible_lock"

    try:
        record = json.loads(raw)
    except (ValueError, UnicodeError):
        return True, None, "ambiguous_profile_lock"
    if not isinstance(record, dict):
        return True, None, "ambiguous_profile_lock"
    return True, record, None


def _is_root_multiplexed_lock(
    lock_record: dict[str, Any],
    *,
    root_pid: int | None,
    root_birth: int | None,
    profile_path: Path,
) -> bool:
    return (
        _is_pid_int(root_pid)
        and type(root_birth) is int
        and not lock_record.get("purpose")
        and type(lock_record.get("pid")) is int
        and type(lock_record.get("start_time")) is int
        and lock_record.get("pid") == root_pid
        and lock_record.get("start_time") == root_birth
        and lock_record.get("kind") == "hermes-gateway"
        and lock_record.get("hermes_home") == str(profile_path)
    )


def _read_owned_json_dict(path: Path, runner_mod) -> tuple[dict[str, Any] | None, str | None]:
    try:
        raw = runner_mod.read(path)
    except runner_mod.Refused as err:
        return None, str(err)
    except OSError:
        return None, "inaccessible_path"
    try:
        data = json.loads(raw)
    except (ValueError, UnicodeError):
        return None, "invalid_json"
    if not isinstance(data, dict):
        return None, "invalid_json"
    return data, None


def _build_base_result(
    *,
    home: Path,
    core: Path,
    runner_path_str: str | None,
    runner_sha256: str | None,
    expected_base: str | None,
    allow_standalone_profile: str | None,
) -> dict[str, Any]:
    voice_home = home / "profiles" / ALLOWED_STANDALONE_PROFILE
    return {
        "schema": 1,
        "mode": "operator_plan_preview",
        "canonical_maintenance_admission": False,
        "requires_canonical_runner_guards_after_voice_stop": True,
        "canonical_admission_pending_voice_stop": False,
        "plan_ready": False,
        "status": "blocked",
        "summary": "",
        "reasons": [],
        "policy": {
            "allow_standalone_profile": allow_standalone_profile,
            "voice_opt_in_active": allow_standalone_profile == ALLOWED_STANDALONE_PROFILE,
            "mutating_actions_performed": False,
        },
        "paths": {
            "home": str(home),
            "core": str(core),
            "runner": runner_path_str,
            "runner_sha256": runner_sha256,
            "expected_base": expected_base,
        },
        "root": {
            "supervisor_kind": None,
            "identity": None,
            "cli_plan": {
                "checked": False,
                "matches": None,
                "kind": None,
                "label": None,
                "scope": None,
                "pid_matches": None,
                "birth_matches": None,
            },
            "gateway": {
                "present": False,
                "pid": None,
                "uid": None,
                "uid_matches": False,
                "birth": None,
                "home_matches": False,
                "native_owned": False,
                "source_matches": False,
                "resume_safe": None,
                "state": None,
                "code_sha": None,
                "code_sha_matches": False,
                "fresh": False,
                "updated_at": None,
                "active_agents": None,
                "active_work_count": None,
                "idle": False,
                "busy": False,
                "work_unknown": True,
            },
            "services": [],
            "backends": [],
        },
        "voice": {
            "opt_in": allow_standalone_profile == ALLOWED_STANDALONE_PROFILE,
            "profile_dir_exists": False,
            "home": str(voice_home),
            "live": False,
            "verified": False,
            "multiplexed_by_root": False,
            "lock_exists": False,
            "lock_held": False,
            "pid_record_exists": False,
            "stale_pid_record": False,
            "pid": None,
            "uid": None,
            "birth": None,
            "native_owned": None,
            "source_matches": None,
            "gateway_cmdline_matches": None,
            "profile_cmdline_matches": None,
            "state_present": False,
            "state": None,
            "code_sha": None,
            "fresh": None,
            "active_agents": None,
            "active_work_count": None,
        },
        "profiles": {
            "checked_count": 0,
            "multiplexed_count": 0,
            "unknown_or_foreign_count": 0,
            "snapshot_others_count": 0,
            "unaccounted_others_count": 0,
        },
    }


def _finalize(result: dict[str, Any], reasons: list[str]) -> dict[str, Any]:
    deduped = sorted(set(reasons))
    result["reasons"] = deduped
    voice_live = bool(result["voice"]["live"])
    result["canonical_admission_pending_voice_stop"] = voice_live
    if not deduped:
        result["plan_ready"] = True
        if voice_live:
            result["status"] = "ready_for_voice_stop_plan"
            result["summary"] = (
                "Operator-plan preview ready: root gateway/dashboard verified idle and "
                "designated standalone 'voice' profile verified live; canonical maintenance "
                "admission still pending separate Voice stop and full pinned runner guards."
            )
        else:
            result["status"] = "ready_no_voice_stop_needed"
            result["summary"] = (
                "Operator-plan preview ready: root gateway/dashboard verified idle and no "
                "standalone 'voice' profile is live; canonical maintenance admission still "
                "requires full pinned runner guards."
            )
    else:
        result["plan_ready"] = False
        result["status"] = "blocked"
        gw = result["root"]["gateway"]
        details = []
        if gw["busy"]:
            details.append(
                f"root active_agents={gw['active_agents']}, active_work_count={gw['active_work_count']}"
            )
        elif gw["work_unknown"] and gw["present"]:
            details.append(
                f"root work unknown (active_agents={gw['active_agents']}, active_work_count={gw['active_work_count']})"
            )
        busy_backends = [b["turns"] for b in result["root"]["backends"] if b["busy"]]
        if busy_backends:
            details.append(f"backend busy turns={busy_backends}")
        suffix = f" ({'; '.join(details)})" if details else ""
        result["summary"] = (
            f"Operator-plan preview blocked before any Voice stop: {', '.join(deduped)}{suffix}."
        )
    return result


def check_operator_readiness(
    home: Path | str,
    *,
    core: Path | str | None = None,
    runner_path: Path | str | None = None,
    allow_standalone_profile: str | None = None,
    lifecycle_factory=None,
    check_cli_plan: bool = True,
) -> dict[str, Any]:
    """Run read-only operator-plan readiness checks and return sanitized metadata.

    Parameters
    ----------
    home:
        Root Hermes home directory (e.g. isolated temp dir in tests or ``~/.hermes``).
    core:
        Optional Hermes core checkout directory; defaults to ``<home>/hermes-agent``.
    runner_path:
        Optional path to canonical ``runner.py`` or pinned ``embedded-runner.py``.
    allow_standalone_profile:
        Opt-in allowance for at most ONE designated standalone profile. Default is
        ``None`` (OFF). The ONLY accepted opt-in value is ``"voice"``.
    lifecycle_factory:
        Optional read-only Lifecycle factory ``(home, core) -> Lifecycle`` for offline tests.
    check_cli_plan:
        When True (default), also runs read-only ``host.cli_plan(stopping=False)`` to verify
        CLI home/core/service/PID binding.
    """
    home_path = Path(home)
    core_path = Path(core) if core is not None else home_path / "hermes-agent"
    reasons: list[str] = []

    try:
        runner_mod, process_probe_code, loaded_runner_path, runner_sha256 = _load_runner_module(
            runner_path
        )
    except Exception as err:
        default_runner, _ = _import_default_runner()
        code = str(err) if isinstance(err, default_runner.Refused) else "runner_load_failed"
        result = _build_base_result(
            home=home_path,
            core=core_path,
            runner_path_str=str(runner_path) if runner_path is not None else None,
            runner_sha256=None,
            expected_base=None,
            allow_standalone_profile=allow_standalone_profile,
        )
        _add_reason(reasons, code)
        return _finalize(result, reasons)

    expected_base = runner_mod.BASE
    result = _build_base_result(
        home=home_path,
        core=core_path,
        runner_path_str=loaded_runner_path,
        runner_sha256=runner_sha256,
        expected_base=expected_base,
        allow_standalone_profile=allow_standalone_profile,
    )

    if allow_standalone_profile is not None and allow_standalone_profile != ALLOWED_STANDALONE_PROFILE:
        _add_reason(reasons, "unsupported_standalone_profile")
        return _finalize(result, reasons)

    # 1. Strict ownership & non-symlink validation for root home and core.
    for target_path, missing_code in (
        (home_path, "missing_home"),
        (core_path, "missing_core"),
    ):
        try:
            runner_mod.owned(target_path, directory=True)
        except runner_mod.Refused as err:
            _add_reason(reasons, str(err))
        except FileNotFoundError:
            _add_reason(reasons, missing_code)
        except OSError:
            _add_reason(reasons, "inaccessible_path")
    if reasons:
        return _finalize(result, reasons)

    # 2. Construct canonical Lifecycle (read-only) to verify interpreter & service definitions.
    factory = lifecycle_factory or runner_mod.lifecycle
    try:
        host = factory(home_path, core_path)
    except runner_mod.Refused as err:
        _add_reason(reasons, str(err))
        return _finalize(result, reasons)
    except OSError:
        _add_reason(reasons, "inaccessible_path")
        return _finalize(result, reasons)
    except Exception:
        _add_reason(reasons, "lifecycle_init_unknown")
        return _finalize(result, reasons)

    identity = host.identity()
    result["root"]["supervisor_kind"] = host.kind
    result["root"]["identity"] = identity

    for root_meta in (home_path / "gateway.pid", home_path / "gateway_state.json"):
        if root_meta.exists() or root_meta.is_symlink():
            try:
                runner_mod.owned(root_meta)
            except runner_mod.Refused as err:
                _add_reason(reasons, str(err))
            except OSError:
                _add_reason(reasons, "inaccessible_path")
    if reasons:
        return _finalize(result, reasons)

    # 3. Collect canonical native snapshot (read-only; never mutated).
    try:
        snapshot = host.snapshot()
    except runner_mod.Refused as err:
        _add_reason(reasons, str(err))
        return _finalize(result, reasons)
    except Exception:
        _add_reason(reasons, "native_probe_unknown")
        return _finalize(result, reasons)

    if (
        not isinstance(snapshot, dict)
        or not isinstance(snapshot.get("backends"), list)
        or not isinstance(snapshot.get("others"), list)
    ):
        _add_reason(reasons, "native_probe_unknown")
        return _finalize(result, reasons)

    my_uid = os.getuid()
    root = snapshot.get("gateway")
    root_pid: int | None = None
    root_birth: int | None = None

    # 4. Validate root gateway identity, source, freshness, and genuine idle.
    gw_out = result["root"]["gateway"]
    if not isinstance(root, dict):
        _add_reason(reasons, "root_gateway_missing")
    else:
        gw_out["present"] = True
        pid_val = root.get("pid")
        birth_val = root.get("birth")
        uid_val = root.get("uid")
        gw_out["pid"] = pid_val if _is_pid_int(pid_val) else None
        gw_out["uid"] = uid_val if type(uid_val) is int else None
        gw_out["uid_matches"] = uid_val == my_uid
        gw_out["birth"] = birth_val if type(birth_val) is int else None
        gw_out["home_matches"] = root.get("home_matches") is True
        gw_out["native_owned"] = root.get("native_owned") is True
        gw_out["source_matches"] = root.get("source_matches") is True
        gw_out["resume_safe"] = (
            root.get("resume_safe") if isinstance(root.get("resume_safe"), bool) else None
        )
        gw_out["state"] = root.get("state") if isinstance(root.get("state"), str) else None
        gw_out["code_sha"] = root.get("code_sha") if isinstance(root.get("code_sha"), str) else None
        gw_out["code_sha_matches"] = root.get("code_sha") == expected_base
        gw_out["fresh"] = root.get("fresh") is True
        gw_out["updated_at"] = (
            root.get("updated_at") if isinstance(root.get("updated_at"), str) else None
        )

        agents = root.get("active_agents")
        work_count = root.get("active_work_count")
        gw_out["active_agents"] = agents if _is_nonneg_int(agents) else None
        gw_out["active_work_count"] = work_count if _is_nonneg_int(work_count) else None

        if _is_pid_int(pid_val):
            root_pid = pid_val
        else:
            _add_reason(reasons, "root_pid_unknown")
        if not gw_out["uid_matches"]:
            _add_reason(reasons, "root_uid_mismatch")
        if type(birth_val) is int:
            root_birth = birth_val
        else:
            _add_reason(reasons, "root_birth_unknown")
        if not gw_out["home_matches"]:
            _add_reason(reasons, "root_home_mismatch")
        if not gw_out["native_owned"]:
            _add_reason(reasons, "root_not_native_owned")
        if not gw_out["source_matches"]:
            _add_reason(reasons, "root_source_mismatch")
        if gw_out["state"] != "running":
            _add_reason(reasons, "root_not_running")
        if not gw_out["fresh"]:
            _add_reason(reasons, "root_status_stale")
        if not gw_out["code_sha_matches"]:
            _add_reason(reasons, "root_code_sha_mismatch")
        if host.kind == "manual" and root.get("resume_safe") is not True:
            _add_reason(reasons, "unknown_launcher")

        agents_known = _is_nonneg_int(agents)
        work_known = _is_nonneg_int(work_count)
        if not agents_known:
            _add_reason(reasons, "root_active_agents_unknown")
        if not work_known:
            _add_reason(reasons, "root_active_work_unknown")
        busy = (agents_known and agents > 0) or (work_known and work_count > 0)
        if busy:
            _add_reason(reasons, "root_busy")
        gw_out["busy"] = busy
        gw_out["work_unknown"] = not (agents_known and work_known)
        gw_out["idle"] = (
            agents_known
            and work_known
            and agents == 0
            and work_count == 0
            and gw_out["fresh"]
            and gw_out["state"] == "running"
        )

    # 5. Optional read-only native CLI plan scope & PID binding check.
    if check_cli_plan:
        cli_out = result["root"]["cli_plan"]
        cli_out["checked"] = True
        try:
            plan = host.cli_plan(stopping=False)
            cli_out["kind"] = plan.get("kind") if isinstance(plan.get("kind"), str) else None
            cli_out["label"] = plan.get("label") if isinstance(plan.get("label"), str) else None
            cli_out["scope"] = plan.get("scope") if isinstance(plan.get("scope"), str) else None
            kind_ok = (
                plan.get("kind") is None
                if host.kind == "manual"
                else plan.get("kind") == host.kind
            )
            if not kind_ok:
                _add_reason(reasons, "native_cli_scope_unknown")
            pid_matches = root_pid is not None and plan.get("pid") == root_pid
            birth_matches = root_birth is not None and plan.get("birth") == root_birth
            cli_out["pid_matches"] = pid_matches
            cli_out["birth_matches"] = birth_matches
            if root_pid is not None and (not pid_matches or not birth_matches):
                _add_reason(reasons, "native_cli_process_mismatch")
            cli_out["matches"] = bool(kind_ok and pid_matches and birth_matches)
        except runner_mod.Refused as err:
            cli_out["matches"] = False
            _add_reason(reasons, str(err))
        except Exception:
            cli_out["matches"] = False
            _add_reason(reasons, "native_cli_scope_unknown")

    # 6. Inspect owned supervisor services (read-only via canonical host._service).
    allowed_services = {(s["label"], s["scope"]) for s in host.services}
    statuses: dict[str, dict[str, Any]] = {}
    for service in host.services:
        svc_entry: dict[str, Any] = {
            "label": service["label"],
            "role": service["role"],
            "scope": service["scope"],
            "path": service["path"],
            "loaded": None,
            "running": None,
            "stopped": None,
            "pid": None,
            "ancestry_matches": None,
        }
        try:
            st = host._service(service)
            statuses[service["label"]] = st
            svc_entry["loaded"] = bool(st.get("loaded"))
            svc_entry["running"] = bool(st.get("running"))
            svc_entry["stopped"] = bool(st.get("stopped"))
            svc_entry["pid"] = st.get("pid") if type(st.get("pid")) is int else None
            if not svc_entry["running"]:
                _add_reason(reasons, "unknown_supervisor")
        except runner_mod.Refused as err:
            _add_reason(reasons, str(err))
        except Exception:
            _add_reason(reasons, "unknown_supervisor")
        result["root"]["services"].append(svc_entry)

    gateway_label = next(
        (s["label"] for s in host.services if s["role"] == "gateway"), None
    )
    if gateway_label is not None and gateway_label in statuses and isinstance(root, dict):
        owner = statuses[gateway_label]
        parents = root.get("parents") if isinstance(root.get("parents"), list) else []
        ancestry_ok = bool(
            owner.get("running")
            and root_pid is not None
            and (owner.get("pid") == root_pid or owner.get("pid") in parents)
        )
        for svc_entry in result["root"]["services"]:
            if svc_entry["label"] == gateway_label:
                svc_entry["ancestry_matches"] = ancestry_ok
        if not ancestry_ok:
            _add_reason(reasons, "gateway_supervisor_mismatch")

    # 7. Validate all discovered backends (dashboard/serve) strictly — no Voice waiver here!
    for service in host.services:
        if service["role"] == "dashboard":
            present_running = any(
                isinstance(b, dict)
                and b.get("running") is True
                and b.get("unit") == service["label"]
                and b.get("scope") == service["scope"]
                for b in snapshot["backends"]
            )
            if not present_running:
                _add_reason(reasons, "dashboard_backend_missing")

    for backend in snapshot["backends"]:
        if not isinstance(backend, dict):
            _add_reason(reasons, "unknown_consumer")
            continue
        b_unit = backend.get("unit") if isinstance(backend.get("unit"), str) else None
        b_scope = backend.get("scope") if isinstance(backend.get("scope"), str) else None
        b_running = backend.get("running") is True
        b_home_ok = backend.get("home_matches") is True
        b_source_ok = backend.get("source_matches") is True
        b_allowed = (b_unit, b_scope) in allowed_services
        b_pid = backend.get("pid") if _is_pid_int(backend.get("pid")) else None
        b_uid = backend.get("uid") if type(backend.get("uid")) is int else None
        b_birth = backend.get("birth") if type(backend.get("birth")) is int else None
        b_uid_ok = (b_uid == my_uid) if b_running else None
        b_turns_raw = backend.get("turns")
        b_turns = b_turns_raw if _is_nonneg_int(b_turns_raw) else None
        b_ancestry_ok: bool | None = None

        if not b_home_ok:
            _add_reason(reasons, "foreign_backend_home")
        if not b_source_ok:
            _add_reason(reasons, "foreign_backend_source")
        if not b_allowed:
            _add_reason(reasons, "unknown_backend_consumer")

        b_busy = False
        b_unknown = False
        b_idle = False
        if b_running:
            if not b_uid_ok or b_birth is None or b_pid is None:
                _add_reason(reasons, "foreign_process")
            if b_unit in statuses:
                owner = statuses[b_unit]
                parents = (
                    backend.get("parents")
                    if isinstance(backend.get("parents"), list)
                    else []
                )
                b_ancestry_ok = bool(
                    owner.get("running")
                    and b_pid is not None
                    and (owner.get("pid") == b_pid or owner.get("pid") in parents)
                )
                for svc_entry in result["root"]["services"]:
                    if svc_entry["label"] == b_unit:
                        svc_entry["ancestry_matches"] = b_ancestry_ok
                if not b_ancestry_ok:
                    _add_reason(reasons, "backend_supervisor_mismatch")
            if b_turns is None:
                b_unknown = True
                _add_reason(reasons, "backend_turns_unknown")
            elif b_turns > 0:
                b_busy = True
                _add_reason(reasons, "backend_busy")
            else:
                b_idle = True

        result["root"]["backends"].append(
            {
                "supervisor": backend.get("supervisor")
                if isinstance(backend.get("supervisor"), str)
                else None,
                "unit": b_unit,
                "scope": b_scope,
                "running": b_running,
                "pid": b_pid,
                "uid": b_uid,
                "uid_matches": b_uid_ok,
                "birth": b_birth,
                "home_matches": b_home_ok,
                "source_matches": b_source_ok,
                "service_allowed": b_allowed,
                "ancestry_matches": b_ancestry_ok,
                "turns": b_turns,
                "idle": b_idle,
                "busy": b_busy,
                "work_unknown": b_unknown,
            }
        )

    # 8. Inspect profiles/* locks & PID records with strict single-'voice' opt-in proof.
    _inspect_profiles_and_voice(
        home_path=home_path,
        core_path=core_path,
        host=host,
        runner_mod=runner_mod,
        process_probe_code=process_probe_code,
        snapshot_others=snapshot["others"],
        root_pid=root_pid,
        root_birth=root_birth,
        expected_base=expected_base,
        allow_standalone_profile=allow_standalone_profile,
        result=result,
        reasons=reasons,
    )

    return _finalize(result, reasons)


def _inspect_profiles_and_voice(
    *,
    home_path: Path,
    core_path: Path,
    host,
    runner_mod,
    process_probe_code: str,
    snapshot_others: list[Any],
    root_pid: int | None,
    root_birth: int | None,
    expected_base: str,
    allow_standalone_profile: str | None,
    result: dict[str, Any],
    reasons: list[str],
) -> None:
    my_uid = os.getuid()
    voice_out = result["voice"]
    profiles_out = result["profiles"]
    profiles_out["snapshot_others_count"] = len(snapshot_others)
    voice_opt_in = allow_standalone_profile == ALLOWED_STANDALONE_PROFILE

    profiles_dir = home_path / "profiles"
    voice_home = profiles_dir / ALLOWED_STANDALONE_PROFILE

    non_root_pid_candidates: list[dict[str, Any]] = []
    voice_lock_record: dict[str, Any] | None = None
    voice_pid_record: dict[str, Any] | None = None
    voice_lock_held_non_root = False
    voice_metadata_failed = False

    if profiles_dir.exists() or profiles_dir.is_symlink():
        try:
            runner_mod.owned(profiles_dir, directory=True)
            entries = sorted(profiles_dir.iterdir(), key=lambda p: p.name)
        except runner_mod.Refused as err:
            _add_reason(reasons, str(err))
            profiles_out["unknown_or_foreign_count"] += 1
            return
        except OSError:
            _add_reason(reasons, "inaccessible_profiles_dir")
            profiles_out["unknown_or_foreign_count"] += 1
            return

        for profile in entries:
            if not (profile.is_dir() or profile.is_symlink()):
                continue
            profiles_out["checked_count"] += 1
            is_voice = (
                profile.name == ALLOWED_STANDALONE_PROFILE
                and profile.parent == profiles_dir
                and profile == voice_home
            )
            if is_voice:
                voice_out["profile_dir_exists"] = True

            try:
                runner_mod.owned(profile, directory=True)
            except runner_mod.Refused as err:
                _add_reason(reasons, str(err))
                if is_voice:
                    _add_reason(reasons, "unsafe_voice_path")
                    voice_metadata_failed = True
                profiles_out["unknown_or_foreign_count"] += 1
                continue
            except OSError:
                _add_reason(reasons, "inaccessible_profile_dir")
                if is_voice:
                    voice_metadata_failed = True
                profiles_out["unknown_or_foreign_count"] += 1
                continue

            # 8a. Lock check (read-only O_RDONLY|O_NOFOLLOW flock probe).
            lock_path = profile / "gateway.lock"
            lock_exists = lock_path.exists() or lock_path.is_symlink()
            if is_voice:
                voice_out["lock_exists"] = lock_exists
            if lock_exists:
                held, lock_rec, lock_err = _probe_lock_readonly(lock_path, runner_mod)
                if is_voice:
                    voice_out["lock_held"] = held
                if lock_err is not None:
                    _add_reason(reasons, lock_err)
                    if is_voice:
                        _add_reason(reasons, "ambiguous_voice_lock")
                        voice_metadata_failed = True
                    else:
                        _add_reason(reasons, "unknown_other_gateway")
                    profiles_out["unknown_or_foreign_count"] += 1
                elif held:
                    assert lock_rec is not None
                    if _is_root_multiplexed_lock(
                        lock_rec,
                        root_pid=root_pid,
                        root_birth=root_birth,
                        profile_path=profile,
                    ):
                        profiles_out["multiplexed_count"] += 1
                        if is_voice:
                            voice_out["multiplexed_by_root"] = True
                    elif is_voice:
                        voice_lock_held_non_root = True
                        voice_lock_record = lock_rec
                        if not voice_opt_in:
                            _add_reason(reasons, "voice_allowance_required")
                            _add_reason(reasons, "other_gateway_running")
                            profiles_out["unknown_or_foreign_count"] += 1
                    else:
                        _add_reason(reasons, "unknown_other_gateway")
                        profiles_out["unknown_or_foreign_count"] += 1

            # 8b. PID file check.
            pid_path = profile / "gateway.pid"
            pid_exists = pid_path.exists() or pid_path.is_symlink()
            if is_voice:
                voice_out["pid_record_exists"] = pid_exists
            if pid_exists:
                pid_rec, pid_err = _read_owned_json_dict(pid_path, runner_mod)
                if pid_err is not None or pid_rec is None:
                    _add_reason(reasons, pid_err or "unknown_other_gateway")
                    if is_voice:
                        _add_reason(reasons, "invalid_voice_pid_record")
                        voice_metadata_failed = True
                    else:
                        _add_reason(reasons, "unknown_other_gateway")
                    profiles_out["unknown_or_foreign_count"] += 1
                    continue
                rec_pid = pid_rec.get("pid")
                rec_birth = pid_rec.get("start_time")
                if not (_is_pid_int(rec_pid) and type(rec_birth) is int):
                    _add_reason(reasons, "unknown_other_gateway")
                    if is_voice:
                        _add_reason(reasons, "invalid_voice_pid_record")
                        voice_metadata_failed = True
                    profiles_out["unknown_or_foreign_count"] += 1
                    continue
                if is_voice:
                    voice_pid_record = pid_rec
                if rec_pid != root_pid:
                    non_root_pid_candidates.append(
                        {
                            "is_voice": is_voice,
                            "profile": profile,
                            "pid": rec_pid,
                            "birth": rec_birth,
                            "record": pid_rec,
                        }
                    )

    # 8c. Real liveness check for all non-root profile PID records via canonical PROCESS_PROBE.
    live_pids: set[int] = set()
    if non_root_pid_candidates:
        probe_input = [
            {"pid": c["pid"], "birth": c["birth"]} for c in non_root_pid_candidates
        ]
        try:
            probe_result = host._native(process_probe_code, json.dumps(probe_input))
            if not isinstance(probe_result, list) or not all(
                type(x) is int for x in probe_result
            ):
                _add_reason(reasons, "native_probe_unknown")
                return
            live_pids = set(probe_result)
        except runner_mod.Refused as err:
            _add_reason(reasons, str(err))
            return
        except Exception:
            _add_reason(reasons, "native_probe_unknown")
            return

    voice_live_candidate: dict[str, Any] | None = None
    for candidate in non_root_pid_candidates:
        is_live = candidate["pid"] in live_pids
        if candidate["is_voice"]:
            if is_live:
                voice_live_candidate = candidate
            else:
                voice_out["stale_pid_record"] = True
        elif is_live:
            _add_reason(reasons, "other_gateway_running")
            profiles_out["unknown_or_foreign_count"] += 1

    # 8d. Strict verification of the single designated standalone 'voice' profile.
    verified_voice_pid: int | None = None
    verified_voice_birth: int | None = None

    if voice_live_candidate is not None or voice_lock_held_non_root:
        voice_out["live"] = True
        if not voice_opt_in:
            _add_reason(reasons, "voice_allowance_required")
            _add_reason(reasons, "other_gateway_running")
            profiles_out["unknown_or_foreign_count"] += 1
        elif not voice_metadata_failed:
            voice_ok = True
            if not voice_lock_held_non_root or voice_lock_record is None:
                _add_reason(reasons, "voice_lock_not_held")
                voice_ok = False
            if voice_pid_record is None:
                _add_reason(reasons, "voice_pid_record_missing")
                voice_ok = False
            if voice_live_candidate is None:
                _add_reason(reasons, "voice_pid_record_stale")
                voice_ok = False

            if voice_ok and voice_lock_record is not None and voice_pid_record is not None and voice_live_candidate is not None:
                v_pid = voice_live_candidate["pid"]
                v_birth = voice_live_candidate["birth"]
                voice_out["pid"] = v_pid
                voice_out["birth"] = v_birth

                # Validate lock record strictly.
                lock_valid = (
                    not voice_lock_record.get("purpose")
                    and voice_lock_record.get("kind") == "hermes-gateway"
                    and voice_lock_record.get("hermes_home") == str(voice_home)
                    and type(voice_lock_record.get("pid")) is int
                    and type(voice_lock_record.get("start_time")) is int
                    and voice_lock_record.get("pid") == v_pid
                    and voice_lock_record.get("start_time") == v_birth
                )
                if not lock_valid:
                    _add_reason(reasons, "voice_lock_mismatch")
                    voice_ok = False

                # Validate PID record strictly.
                if voice_pid_record.get("kind") != "hermes-gateway":
                    _add_reason(reasons, "invalid_voice_pid_record")
                    voice_ok = False
                if voice_pid_record.get("hermes_home") != str(voice_home):
                    _add_reason(reasons, "voice_home_mismatch")
                    voice_ok = False
                if not _argv_matches_core_source(voice_pid_record.get("argv"), core_path):
                    _add_reason(reasons, "voice_source_mismatch")
                    voice_ok = False

                # Validate optional voice gateway_state.json ownership before probing.
                voice_state_path = voice_home / "gateway_state.json"
                if voice_state_path.exists() or voice_state_path.is_symlink():
                    state_rec, state_err = _read_owned_json_dict(voice_state_path, runner_mod)
                    if state_err is not None or state_rec is None:
                        _add_reason(reasons, "voice_state_invalid")
                        if state_err in ("symlink", "unowned_path", "linked_file", "wrong_file_type"):
                            _add_reason(reasons, state_err)
                        voice_ok = False

                # Live kernel & native get_running_pid verification via VOICE_PROBE.
                try:
                    v_probe = host._native(
                        VOICE_PROBE,
                        str(voice_home),
                        str(v_pid),
                        str(v_birth),
                    )
                except runner_mod.Refused as err:
                    _add_reason(reasons, str(err))
                    v_probe = None
                    voice_ok = False
                except Exception:
                    _add_reason(reasons, "voice_probe_unknown")
                    v_probe = None
                    voice_ok = False

                if not isinstance(v_probe, dict):
                    _add_reason(reasons, "voice_probe_unknown")
                    voice_ok = False
                else:
                    voice_out["uid"] = (
                        v_probe.get("uid") if type(v_probe.get("uid")) is int else None
                    )
                    voice_out["native_owned"] = v_probe.get("native_owned") is True
                    voice_out["source_matches"] = v_probe.get("source_matches") is True
                    voice_out["gateway_cmdline_matches"] = (
                        v_probe.get("gateway_cmdline_matches") is True
                    )
                    voice_out["profile_cmdline_matches"] = (
                        v_probe.get("profile_cmdline_matches") is True
                    )
                    voice_out["state_present"] = v_probe.get("state_present") is True
                    voice_out["state"] = (
                        v_probe.get("state") if isinstance(v_probe.get("state"), str) else None
                    )
                    voice_out["code_sha"] = (
                        v_probe.get("code_sha")
                        if isinstance(v_probe.get("code_sha"), str)
                        else None
                    )
                    voice_out["fresh"] = (
                        v_probe.get("fresh") if isinstance(v_probe.get("fresh"), bool) else None
                    )
                    v_agents = v_probe.get("active_agents")
                    v_work = v_probe.get("active_work_count")
                    voice_out["active_agents"] = (
                        v_agents if _is_nonneg_int(v_agents) else None
                    )
                    voice_out["active_work_count"] = (
                        v_work if _is_nonneg_int(v_work) else None
                    )

                    if v_probe.get("alive") is not True:
                        _add_reason(reasons, "voice_pid_not_live")
                        voice_ok = False
                    if v_probe.get("same_uid") is not True or v_probe.get("uid") != my_uid:
                        _add_reason(reasons, "voice_uid_mismatch")
                        voice_ok = False
                    if v_probe.get("birth_matches") is not True or v_probe.get("birth") != v_birth:
                        _add_reason(reasons, "voice_birth_mismatch")
                        voice_ok = False
                    if not voice_out["source_matches"]:
                        _add_reason(reasons, "voice_source_mismatch")
                        voice_ok = False
                    if not voice_out["gateway_cmdline_matches"]:
                        _add_reason(reasons, "voice_cmdline_mismatch")
                        voice_ok = False
                    if not voice_out["profile_cmdline_matches"]:
                        _add_reason(reasons, "voice_profile_mismatch")
                        voice_ok = False
                    if not voice_out["native_owned"]:
                        _add_reason(reasons, "voice_not_native_owned")
                        voice_ok = False

                    if voice_out["state_present"]:
                        if v_probe.get("state_valid") is not True:
                            _add_reason(reasons, "voice_state_invalid")
                            voice_ok = False
                        elif v_probe.get("state_home_matches") is False:
                            _add_reason(reasons, "voice_home_mismatch")
                            voice_ok = False
                        if (
                            v_probe.get("state_pid_matches") is True
                            and v_probe.get("state_birth_matches") is True
                        ):
                            if (
                                voice_out["code_sha"] is not None
                                and voice_out["code_sha"] != expected_base
                            ):
                                _add_reason(reasons, "voice_source_mismatch")
                                voice_ok = False
                            if (
                                (voice_out["active_agents"] is not None and voice_out["active_agents"] > 0)
                                or (
                                    voice_out["active_work_count"] is not None
                                    and voice_out["active_work_count"] > 0
                                )
                            ):
                                _add_reason(reasons, "voice_busy")
                                voice_ok = False

                if voice_ok:
                    voice_out["verified"] = True
                    verified_voice_pid = v_pid
                    verified_voice_birth = v_birth
                else:
                    profiles_out["unknown_or_foreign_count"] += 1

    # 8e. Cross-check canonical snapshot['others']: every entry must be accounted for!
    unaccounted = 0
    matched_verified_voice = 0
    for other in snapshot_others:
        if not isinstance(other, dict):
            unaccounted += 1
            continue
        o_pid = other.get("pid")
        o_birth = other.get("birth")
        o_uid = other.get("uid")
        if (
            verified_voice_pid is not None
            and verified_voice_birth is not None
            and o_pid == verified_voice_pid
            and o_birth == verified_voice_birth
            and o_uid == my_uid
            and matched_verified_voice == 0
        ):
            matched_verified_voice += 1
        else:
            unaccounted += 1

    profiles_out["unaccounted_others_count"] = unaccounted
    if unaccounted > 0:
        _add_reason(reasons, "other_gateway_running")
        profiles_out["unknown_or_foreign_count"] += unaccounted
    if verified_voice_pid is not None and matched_verified_voice != 1:
        _add_reason(reasons, "voice_snapshot_mismatch")
        voice_out["verified"] = False


def _build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="operator_readiness",
        description=(
            "Read-only operator-plan preview before any separately approved standalone "
            "Voice stop. NOT canonical maintenance admission; executes no stops or writes."
        ),
    )
    parser.add_argument(
        "--home",
        default=None,
        help="Root Hermes home directory (default when invoked directly: ~/.hermes).",
    )
    parser.add_argument(
        "--core",
        default=None,
        help="Hermes core checkout directory (default: <home>/hermes-agent).",
    )
    parser.add_argument(
        "--runner",
        default=None,
        help="Optional path to canonical runner.py or pinned embedded-runner.py.",
    )
    parser.add_argument(
        "--allow-standalone-profile",
        default=None,
        help=(
            "Opt-in allowance for at most ONE designated standalone profile "
            "(default: OFF; only 'voice' is permitted)."
        ),
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = _build_arg_parser()
    args = parser.parse_args(argv)
    home = Path(args.home) if args.home is not None else Path.home() / ".hermes"
    result = check_operator_readiness(
        home,
        core=args.core,
        runner_path=args.runner,
        allow_standalone_profile=args.allow_standalone_profile,
    )
    print(json.dumps(result, sort_keys=True))
    return 0 if result["plan_ready"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
