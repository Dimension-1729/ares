"""JSON-in / JSON-out entrypoints for the embedded iOS CPython host (AresPythonHost.c).

``ares_py_call_json(module, function, json_arg)`` invokes ``function(json_arg)``
with a single UTF-8 JSON object string and expects a UTF-8 JSON object string back.
This module keeps the C bridge tiny and delegates all lifecycle work to
:mod:`ares_local_runtime.runtime_service`.
"""

from __future__ import annotations

import json
import os
import sqlite3
import ssl
import sys
from typing import Any

from ares_local_runtime import runtime_service


def _parse_args(payload_json: str) -> dict[str, Any]:
    if not payload_json:
        return {}
    parsed = json.loads(payload_json)
    if not isinstance(parsed, dict):
        raise ValueError("JSON payload must be an object")
    return parsed


def extract_hermes_snapshot_json(payload_json: str) -> str:
    args = _parse_args(payload_json)
    return runtime_service.extract_hermes_snapshot(
        archive_path=str(args["archive_path"]),
        manifest_path=str(args["manifest_path"]),
        snapshot_root=str(args["snapshot_root"]),
    )


def start_local_hermes_json(payload_json: str) -> str:
    args = _parse_args(payload_json)
    llama_lib = str(args.get("llama_library_path") or "")
    if llama_lib:
        os.environ["ARES_LLAMA_LIBRARY"] = llama_lib
    if "n_gpu_layers" in args and args["n_gpu_layers"] is not None:
        os.environ["ARES_LLAMA_GPU_LAYERS"] = str(int(args["n_gpu_layers"]))
    return runtime_service.start_local_hermes(
        home_dir=str(args["home_dir"]),
        source_dir=str(args["source_dir"]),
        model_path=str(args.get("model_path") or ""),
        model_id=str(args.get("model_id") or "qwen3-0.6b-q8_0"),
        n_ctx=int(args.get("n_ctx", 2048)),
        n_threads=int(args.get("n_threads", 2)),
        tmp_dir=str(args.get("tmp_dir") or ""),
        draft_model_path=str(args.get("draft_model_path") or ""),
        supports_tools=bool(args.get("supports_tools", False)),
    )


def stop_local_hermes_json(payload_json: str = "{}") -> str:
    _parse_args(payload_json)
    return runtime_service.stop_local_hermes()


def unload_local_model_json(payload_json: str = "{}") -> str:
    args = _parse_args(payload_json)
    return runtime_service.unload_local_model(reason=str(args.get("reason") or "background"))


def ensure_local_model_loaded_json(payload_json: str = "{}") -> str:
    args = _parse_args(payload_json)
    llama_lib = str(args.get("llama_library_path") or "")
    if llama_lib:
        os.environ["ARES_LLAMA_LIBRARY"] = llama_lib
    if "n_gpu_layers" in args and args["n_gpu_layers"] is not None:
        os.environ["ARES_LLAMA_GPU_LAYERS"] = str(int(args["n_gpu_layers"]))
    return runtime_service.ensure_local_model_loaded(model_path=str(args.get("model_path") or ""))


def get_runtime_status_json(payload_json: str = "{}") -> str:
    _parse_args(payload_json)
    return runtime_service.get_runtime_status()


def llama_model_info_json(payload_json: str = "{}") -> str:
    _parse_args(payload_json)
    with runtime_service._RUNTIME_LOCK:
        backend = runtime_service._RUNTIME_STATE.get("backend")
        llama_srv = runtime_service._RUNTIME_STATE.get("llama_srv")
        if backend is None:
            return json.dumps({"ok": True, "loaded": False})
        info = dict(backend.model_info())
        if llama_srv is not None and getattr(llama_srv, "last_generation_stats", None):
            info["last_generation_stats"] = dict(llama_srv.last_generation_stats)
        return json.dumps(info)


def selftest_json(payload_json: str = "{}") -> str:
    """In-process capability probe (zero network calls, no secrets)."""
    args = _parse_args(payload_json)
    llama_lib = str(args.get("llama_library_path") or os.environ.get("ARES_LLAMA_LIBRARY") or "")
    modules_ok: dict[str, bool] = {}
    module_errors: dict[str, str] = {}
    for mod in ("pydantic_core", "pydantic", "jiter", "openai", "fastapi", "uvicorn", "starlette",
                "aiohttp", "markupsafe", "charset_normalizer", "multidict", "psutil",
                "cffi", "cryptography", "rpds", "ruamel.yaml", "certifi"):
        try:
            __import__(mod)
            modules_ok[mod] = True
        except Exception as exc:
            modules_ok[mod] = False
            module_errors[mod] = f"{type(exc).__name__}: {exc}"

    fts5_ok = False
    try:
        conn = sqlite3.connect(":memory:")
        conn.execute("CREATE VIRTUAL TABLE t USING fts5(body)")
        conn.execute("INSERT INTO t(body) VALUES ('hermes ios runtime')")
        rows = conn.execute("SELECT body FROM t WHERE t MATCH 'hermes'").fetchall()
        conn.close()
        fts5_ok = len(rows) == 1
    except Exception as exc:
        module_errors["sqlite3_fts5"] = f"{type(exc).__name__}: {exc}"

    llama_info: dict[str, Any] = {}
    if llama_lib:
        try:
            from ares_local_runtime.ctypes_llama_backend import CtypesLlamaBackend

            backend = CtypesLlamaBackend(library_path=llama_lib)
            llama_info = backend.build_info()
        except Exception as exc:
            llama_info = {"ok": False, "error": f"{type(exc).__name__}: {exc}"}

    policy_ok = True
    policy: dict[str, Any] = {}
    if sys.platform == "ios":
        from tools.registry import registry
        from ares_local_runtime.ios_policy import ALLOWED_TOOLS
        import subprocess
        denied = json.loads(registry.dispatch("execute_code", {"code": "raise RuntimeError('must not run')"}))
        policy["unsafe_tool_denied"] = denied.get("error_type") == "ios_policy"
        policy["visible_tools_allowlisted"] = all(
            item["function"]["name"] in ALLOWED_TOOLS
            for item in registry.get_definitions({"execute_code", "terminal", "write_file", "web_search"}, quiet=True)
        )
        try:
            subprocess.run(["/usr/bin/true"], check=True)
            policy["subprocess_denied"] = False
        except (PermissionError, OSError, NotImplementedError):
            policy["subprocess_denied"] = True
        policy_ok = all(policy.values())

    return json.dumps(
        {
            "ok": all(modules_ok.values()) and fts5_ok and policy_ok,
            "ios_policy": policy,
            "python_version": sys.version,
            "platform": sys.platform,
            "ssl": ssl.OPENSSL_VERSION,
            "sqlite3": sqlite3.sqlite_version,
            "sqlite3_fts5": fts5_ok,
            "modules": modules_ok,
            "errors": module_errors,
            "llama": llama_info,
            "mem_kb": runtime_service.read_proc_memory_kb(),
        }
    )
