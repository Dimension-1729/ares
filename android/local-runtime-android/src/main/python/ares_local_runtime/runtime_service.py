"""Production on-device Hermes + llama.cpp JNI service running inside `:local_hermes`.

Full mobile runtime: network enabled for cloud providers (the V1 offline socket/DNS guard is
gone), a persistent merge-only ``config.yaml`` (see ``mobile_config``), the
``HERMES_MOBILE_PYTHON``/``HERMES_MOBILE_SHELL`` process-environment contract plus a standalone
CPython home for the launcher (see ``mobile_env``), and a foreground-only local model: Android
background/trim-memory unloads only the llama.cpp weights while Hermes keeps serving cloud turns.

The local llama server stays loopback-only (127.0.0.1, OS-assigned port) and bearer-authenticated.
No test probe endpoints, deterministic mock servers, or process-kill hooks.
"""

from __future__ import annotations

import asyncio
import hashlib
import json
import os
import secrets
import shutil
import socket
import sys
import tarfile
import threading
import time
import traceback
from pathlib import Path
from typing import Any

from ares_local_runtime.active_work import (
    active_background_work,
    clear_side_agent_work,
    install_side_agent_tracking,
)
from ares_local_runtime.local_llama_server import JniLlamaBackend, LocalLlamaHttpServer
from ares_local_runtime.mobile_asgi import MobileHermesAsgiApp

_RUNTIME_LOCK = threading.Lock()
_RUNTIME_STATE: dict[str, Any] = {}
_ENV_STATE: dict[str, Any] = {}


def ensure_hermes_source_on_path(source_dir: str) -> str:
    """Prepend real-filesystem Hermes source directory to sys.path (never Chaquopy zip)."""
    resolved = str(Path(source_dir).resolve())
    if resolved not in sys.path:
        sys.path.insert(0, resolved)
    return resolved


def extract_hermes_snapshot(archive_path: str, manifest_path: str, snapshot_root: str) -> str:
    """Verify SHA-256 of bundled Hermes .tgz snapshot and extract onto the real Android filesystem."""
    archive = Path(archive_path)
    manifest = json.loads(Path(manifest_path).read_text(encoding="utf-8"))
    expected_sha = str(manifest["archive_sha256"])
    commit = str(manifest["commit"])

    h = hashlib.sha256()
    with archive.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    actual_sha = h.hexdigest()
    if actual_sha != expected_sha:
        raise ValueError(f"Hermes snapshot SHA-256 mismatch: expected {expected_sha}, got {actual_sha}")

    dest = Path(snapshot_root) / commit / "source"
    marker = dest / ".verified_sha256"
    if marker.is_file() and marker.read_text(encoding="utf-8").strip() == expected_sha:
        ensure_hermes_source_on_path(str(dest))
        return json.dumps(
            {
                "ok": True,
                "cached": True,
                "commit": commit,
                "source_dir": str(dest),
                "archive_sha256": actual_sha,
            }
        )

    staging = Path(snapshot_root) / f".staging-{commit}-{os.getpid()}"
    if staging.exists():
        shutil.rmtree(staging)
    staging.mkdir(parents=True, exist_ok=True)
    resolved_staging = staging.resolve()
    count = 0
    try:
        with tarfile.open(archive, "r:gz") as tf:
            for member in tf.getmembers():
                if member.name.startswith("/") or ".." in member.name.split("/"):
                    raise ValueError(f"Unsafe member path: {member.name}")
                if member.issym() or member.islnk():
                    raise ValueError(f"Symlink/hardlink disallowed in Hermes snapshot: {member.name}")
                if not member.isfile():
                    continue
                out = (staging / member.name).resolve()
                if not out.is_relative_to(resolved_staging):
                    raise ValueError(f"Member escaped snapshot dir: {member.name}")
                out.parent.mkdir(parents=True, exist_ok=True)
                src = tf.extractfile(member)
                if src is None:
                    continue
                with src, out.open("wb") as dst:
                    shutil.copyfileobj(src, dst)
                count += 1
        (staging / ".verified_sha256").write_text(expected_sha, encoding="utf-8")
        dest.parent.mkdir(parents=True, exist_ok=True)
        if dest.exists():
            shutil.rmtree(dest)
        staging.rename(dest)
    except Exception:
        shutil.rmtree(staging, ignore_errors=True)
        raise

    ensure_hermes_source_on_path(str(dest))
    return json.dumps(
        {
            "ok": True,
            "cached": False,
            "commit": commit,
            "file_count": count,
            "source_dir": str(dest),
            "archive_sha256": actual_sha,
        }
    )


def _create_llama_backend() -> Any:
    """Select the native llama.cpp adapter.

    Android ALWAYS uses Chaquopy JNI (``JniLlamaBackend``) so existing Android
    behaviour and tests are unchanged. On iOS (or macOS when
    ``ARES_LLAMA_LIBRARY`` is configured), bind ``AresLlama.framework`` /
    ``libares_llama.dylib`` via :class:`CtypesLlamaBackend`.
    """
    if sys.platform != "android" and (sys.platform == "ios" or os.environ.get("ARES_LLAMA_LIBRARY")):
        from ares_local_runtime.ctypes_llama_backend import CtypesLlamaBackend

        return CtypesLlamaBackend()
    return JniLlamaBackend()


def read_proc_memory_kb() -> dict[str, int]:
    out: dict[str, int] = {}
    try:
        for line in Path("/proc/self/status").read_text(encoding="utf-8").splitlines():
            for key in ("VmRSS:", "VmHWM:"):
                if line.startswith(key):
                    parts = line.split()
                    if len(parts) >= 2 and parts[1].isdigit():
                        out[key[:-1]] = int(parts[1])
    except OSError:
        pass
    try:
        for line in Path("/proc/meminfo").read_text(encoding="utf-8").splitlines():
            for key in ("MemTotal:", "MemAvailable:"):
                if line.startswith(key):
                    parts = line.split()
                    if len(parts) >= 2 and parts[1].isdigit():
                        out[key[:-1]] = int(parts[1])
    except OSError:
        pass
    if "VmHWM" not in out and sys.platform in ("ios", "darwin"):
        try:
            import resource

            # On Darwin/iOS ru_maxrss is reported in bytes.
            max_rss = int(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)
            if max_rss > 0:
                out["VmHWM"] = max_rss // 1024
        except Exception:
            pass
    return out


def prepare_mobile_environment(
    home_dir: str,
    source_dir: str,
    native_lib_dir: str = "",
    apk_path: str = "",
    tmp_dir: str = "",
    llama_token: str | None = None,
) -> dict[str, Any]:
    """Apply the HERMES_MOBILE_* env contract (before any Hermes import). Never raises.

    The standalone CPython home is extracted once per APK build; a failure there leaves Hermes
    running with ``python_cli_ready: false`` (and no ``HERMES_MOBILE_PYTHON``) rather than
    failing the whole runtime. On iOS, fork/exec is forbidden so no CLI launcher is configured.
    """
    from ares_local_runtime import mobile_env

    home = Path(home_dir)
    if sys.platform == "ios":
        ios_tmp = tmp_dir or str(home / "tmp")
        env: dict[str, str] = {
            "HERMES_HOME": str(home),
            "HOME": str(home),
            "TMPDIR": ios_tmp,
            "PYTHONPATH": str(source_dir),
            "HERMES_MOBILE_PYTHONPATH": str(source_dir),
            "PYTHONUNBUFFERED": "1",
        }
        if not os.environ.get("SSL_CERT_FILE"):
            try:
                import certifi

                ca = certifi.where()
                if ca and Path(ca).is_file():
                    env["SSL_CERT_FILE"] = ca
            except Exception:
                pass
        applied = mobile_env.apply_mobile_environment(env, managed_llama_token=llama_token)
        _ENV_STATE.clear()
        _ENV_STATE.update(
            {
                "python_cli_ready": False,
                "python_cli_error": "ios_no_subprocess",
                "python_home_cached": False,
                "python_home_key": "",
                "removed_env": applied.get("removed", []),
            }
        )
        return dict(_ENV_STATE)
    python_home: dict[str, Any] | None = None
    error = ""
    if native_lib_dir and apk_path:
        try:
            python_home = mobile_env.prepare_python_home(apk_path, str(home.parent / "python-home"))
        except Exception as exc:  # pragma: no cover - device-specific
            error = f"{type(exc).__name__}: {exc}"
    launcher = Path(native_lib_dir) / mobile_env.LAUNCHER_NAME if native_lib_dir else None
    env = mobile_env.build_mobile_environment(
        home_dir=str(home),
        native_lib_dir=native_lib_dir or "",
        tmp_dir=tmp_dir or str(home / "tmp"),
        hermes_source_dir=source_dir,
        python_home=python_home,
    )
    ready = bool(python_home and launcher is not None and launcher.is_file())
    if not ready:
        env.pop("HERMES_MOBILE_PYTHON", None)
        if not native_lib_dir:
            env.pop("LD_LIBRARY_PATH", None)
        if not error:
            error = "launcher_missing" if native_lib_dir else "native_lib_dir_not_provided"
    applied = mobile_env.apply_mobile_environment(env, managed_llama_token=llama_token)
    _ENV_STATE.clear()
    _ENV_STATE.update(
        {
            "python_cli_ready": ready,
            "python_cli_error": "" if ready else error,
            "python_home_cached": bool(python_home and python_home.get("cached")),
            "python_home_key": str((python_home or {}).get("key", "")),
            "removed_env": applied.get("removed", []),
        }
    )
    return dict(_ENV_STATE)


_SELFTEST_CODE = r'''
import importlib.metadata
import json
import sqlite3
import ssl
import sys

import _cffi_backend
import cffi
ffi = cffi.FFI()
cffi_buf = ffi.new("uint8_t[]", b"ares")
assert ffi.string(cffi_buf, 4) == b"ares"

import cryptography
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
private_key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
private_pem = private_key.private_bytes(
    serialization.Encoding.PEM,
    serialization.PrivateFormat.PKCS8,
    serialization.NoEncryption(),
)
loaded_key = serialization.load_pem_private_key(private_pem, password=None)
message = b"ares-android-native-crypto"
signature = loaded_key.sign(message, padding.PKCS1v15(), hashes.SHA256())
loaded_key.public_key().verify(signature, message, padding.PKCS1v15(), hashes.SHA256())
fernet = Fernet(Fernet.generate_key())
assert fernet.decrypt(fernet.encrypt(message)) == message

from google.oauth2 import service_account
google_info = {
    "type": "service_account",
    "project_id": "ares-import-proof",
    "private_key_id": "local-proof",
    "private_key": private_pem.decode("ascii"),
    "client_email": "proof@ares-import-proof.iam.gserviceaccount.com",
    "client_id": "1234567890",
    "auth_uri": "https://accounts.google.com/o/oauth2/auth",
    "token_uri": "https://oauth2.googleapis.com/token",
}
google_credentials = service_account.Credentials.from_service_account_info(
    google_info, scopes=["https://www.googleapis.com/auth/cloud-platform"],
)
google_assertion = google_credentials._make_authorization_grant_assertion()
assert isinstance(google_assertion, (str, bytes)) and google_assertion.count(b"." if isinstance(google_assertion, bytes) else ".") == 2

from azure.identity import ClientSecretCredential
import msal
azure_credential = ClientSecretCredential("proof-tenant", "proof-client", "not-a-real-secret")
assert azure_credential is not None

import rpds
rpds_map = rpds.HashTrieMap({"native": True}).insert("cp314", True)
assert rpds_map["native"] is True and rpds_map["cp314"] is True

hermes_provider_adapters = {}
if sys.platform == "android":
    from agent import azure_identity_adapter, vertex_adapter
    assert vertex_adapter._ensure_google_auth() is True
    assert azure_identity_adapter.has_azure_identity_installed() is True
    assert azure_identity_adapter._install_failure(allow_install=False) is None
    hermes_provider_adapters = {
        "vertex_adapter_google_auth": True,
        "azure_identity_adapter_import": True,
    }

print(json.dumps({
    "version": sys.version,
    "executable": sys.executable,
    "platform": sys.platform,
    "ssl": ssl.OPENSSL_VERSION,
    "sqlite3": sqlite3.sqlite_version,
    "native_dependency_proof": {
        "cffi_version": importlib.metadata.version("cffi"),
        "cffi_backend": getattr(_cffi_backend, "__file__", "built-in"),
        "cffi_buffer_roundtrip": True,
        "cryptography_version": cryptography.__version__,
        "rsa_pkcs8_load_sign_verify": True,
        "fernet_roundtrip": True,
        "google_auth_version": importlib.metadata.version("google-auth"),
        "google_service_account_jwt_assertion": True,
        "azure_identity_version": importlib.metadata.version("azure-identity"),
        "msal_version": importlib.metadata.version("msal"),
        "azure_client_secret_credential_constructed": True,
        "rpds_version": importlib.metadata.version("rpds-py"),
        "rpds_map_operation": True,
        "hermes_provider_adapters": hermes_provider_adapters,
        "network_requests": 0,
    },
}))
'''


def run_python_cli_selftest(home_dir: str, *, environ: dict[str, str] | None = None, timeout: float = 120.0) -> dict[str, Any]:
    """Spawn ``$HERMES_MOBILE_PYTHON -c ...`` as a child of THIS runtime process; record the result.

    Non-secret capability evidence (version, ssl/sqlite3 versions) written to
    ``$HERMES_HOME/logs/ares-python-cli-selftest.json`` and kept in runtime status.
    """
    import subprocess

    env = dict(os.environ if environ is None else environ)
    exe = env.get("HERMES_MOBILE_PYTHON", "")
    result: dict[str, Any] = {"ok": False, "parent_pid": os.getpid(), "at": int(time.time())}
    if not exe:
        result["error"] = "HERMES_MOBILE_PYTHON not set"
    else:
        t0 = time.monotonic()
        try:
            proc = subprocess.run([exe, "-c", _SELFTEST_CODE], env=env, capture_output=True, text=True,
                                  timeout=timeout, cwd=str(home_dir))
            result["returncode"] = proc.returncode
            result["elapsed_ms"] = int((time.monotonic() - t0) * 1000)
            if proc.returncode == 0:
                info = json.loads(proc.stdout.strip().splitlines()[-1])
                result.update(info)
                result["ok"] = True
            else:
                result["stderr_tail"] = proc.stderr.strip().splitlines()[-6:]
        except Exception as exc:
            result["error"] = f"{type(exc).__name__}: {exc}"
    try:
        logs = Path(home_dir) / "logs"
        logs.mkdir(parents=True, exist_ok=True)
        (logs / "ares-python-cli-selftest.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    except OSError:
        pass
    _ENV_STATE["python_cli_selftest"] = {k: result.get(k) for k in ("ok", "returncode", "version", "error")}
    return result


def _load_model_locked(backend: Any) -> dict[str, Any]:
    return backend.load_model(
        _RUNTIME_STATE["model_path"],
        draft_model_path=str(_RUNTIME_STATE.get("draft_model_path") or ""),
        n_ctx=int(_RUNTIME_STATE["n_ctx"]),
        n_batch=256,
        n_threads=int(_RUNTIME_STATE["n_threads"]),
    )


def _running_reply_locked() -> dict[str, Any]:
    backend = _RUNTIME_STATE.get("backend")
    info = backend.model_info() if backend is not None else {"loaded": False}
    return {
        "ok": True,
        "already_running": True,
        "pid": os.getpid(),
        "port": _RUNTIME_STATE["port"],
        "token": _RUNTIME_STATE["token"],
        "model_id": _RUNTIME_STATE["model_id"],
        "model_loaded": bool(info.get("loaded")),
        "n_ctx": int(info.get("n_ctx", _RUNTIME_STATE.get("n_ctx", 0)) or _RUNTIME_STATE.get("n_ctx", 0)),
        "n_threads": int(info.get("n_threads", _RUNTIME_STATE.get("n_threads", 0)) or _RUNTIME_STATE.get("n_threads", 0)),
        **{k: _ENV_STATE.get(k) for k in ("python_cli_ready", "python_cli_error")},
    }


def _ensure_local_model_loaded_locked() -> dict[str, Any]:
    """Load/register Qwen on demand without interrupting the Hermes dashboard."""
    if _RUNTIME_STATE.get("server") is None:
        return {"ok": False, "error_code": "not_running", "error": "Local Hermes is not running."}
    if not _RUNTIME_STATE.get("model_path"):
        return {
            "ok": False,
            "error_code": "model_not_installed",
            "error": "No on-device GGUF model is installed. Download or import one first.",
        }
    backend = _RUNTIME_STATE.get("backend")
    if backend is not None and backend.model_info().get("loaded"):
        return {"ok": True, "already_loaded": True}

    t0 = time.monotonic()
    created_backend = False
    created_llama = False
    llama_srv = _RUNTIME_STATE.get("llama_srv")
    try:
        if backend is None:
            backend = _create_llama_backend()
            backend.init()
            created_backend = True
        info = _load_model_locked(backend)
        if not info.get("ok") or not info.get("loaded"):
            if created_backend and backend is not None:
                try:
                    backend.unload()
                except Exception:
                    pass
            return {
                "ok": False,
                "already_loaded": False,
                "load_ms": int((time.monotonic() - t0) * 1000),
                "error_code": str(info.get("error_code") or "model_load_failed"),
                "error": str(info.get("error") or "Failed to load local GGUF model"),
            }
        if llama_srv is None:
            llama_srv = LocalLlamaHttpServer(
                backend,
                model_id=str(_RUNTIME_STATE["model_id"]),
                default_max_tokens=256,
                max_tokens_cap=512,
                min_output_reserve=64,
                default_enable_thinking=False,
            )
            llama_port = llama_srv.start()
            created_llama = True
            # A cloud-only start deliberately omitted this provider. Register it
            # only now that its authenticated loopback listener really exists.
            from ares_local_runtime.mobile_config import write_runtime_config

            home = Path(str(_RUNTIME_STATE["home_dir"]))
            write_runtime_config(
                home,
                local_base_url=f"http://127.0.0.1:{llama_port}/v1",
                local_api_key=llama_srv.token,
                model_id=str(_RUNTIME_STATE["model_id"]),
                context_length=int(info.get("n_ctx", _RUNTIME_STATE["n_ctx"])),
                workspace=home / "workspace",
                bundled_plugins_root=Path(str(_RUNTIME_STATE["source_dir"])) / "ares_plugins",
                local_model_available=True,
            )
        _RUNTIME_STATE.update(
            {
                "backend": backend,
                "llama_srv": llama_srv,
                "n_ctx": int(info.get("n_ctx", _RUNTIME_STATE["n_ctx"])),
                "n_threads": int(info.get("n_threads", _RUNTIME_STATE["n_threads"])),
            }
        )
        return {
            "ok": True,
            "already_loaded": False,
            "load_ms": int((time.monotonic() - t0) * 1000),
        }
    except Exception as exc:
        if created_llama and llama_srv is not None:
            try:
                llama_srv.stop()
            except Exception:
                pass
        if created_backend and backend is not None:
            try:
                backend.unload()
            except Exception:
                pass
        return {"ok": False, "error_code": type(exc).__name__, "error": str(exc)}


def start_local_hermes(
    home_dir: str,
    source_dir: str,
    model_path: str = "",
    model_id: str = "qwen3-0.6b-q8_0",
    n_ctx: int = 2048,
    n_threads: int = 2,
    native_lib_dir: str = "",
    apk_path: str = "",
    tmp_dir: str = "",
    draft_model_path: str = "",
    supports_tools: bool = False,
) -> str:
    """Boot private on-device Hermes (network enabled) + embedded llama.cpp JNI on loopback.

    Idempotent: if Hermes is already serving, a background-unloaded local model is reloaded and the
    existing endpoint/session token are returned (an active cloud turn is never interrupted).
    """
    with _RUNTIME_LOCK:
        if _RUNTIME_STATE.get("server") is not None:
            if model_path and not _RUNTIME_STATE.get("model_path"):
                _RUNTIME_STATE["model_path"] = model_path
            if _RUNTIME_STATE.get("model_path") and (sys.platform != "ios" or model_path):
                loaded = _ensure_local_model_loaded_locked()
                if not loaded.get("ok"):
                    reply = _running_reply_locked()
                    reply.update(
                        {
                            "model_reload_error_code": str(loaded.get("error_code") or "model_load_failed"),
                            "model_reload_error": str(loaded.get("error") or "Failed to reload local GGUF model"),
                        }
                    )
                    return json.dumps(reply)
            return json.dumps(_running_reply_locked())

        backend: Any = None
        llama_srv: LocalLlamaHttpServer | None = None
        try:
            ensure_hermes_source_on_path(source_dir)

            safe_ctx = max(2048, min(int(n_ctx), 65536))
            safe_threads = max(1, min(int(n_threads), 4))

            model_info: dict[str, Any] = {"loaded": False, "n_ctx": safe_ctx, "n_threads": safe_threads}
            llama_port = 0
            if model_path:
                backend = _create_llama_backend()
                backend.init()
                model_info = backend.load_model(
                    model_path,
                    draft_model_path=draft_model_path,
                    n_ctx=safe_ctx,
                    n_batch=256,
                    n_threads=safe_threads,
                )
                if not model_info.get("ok") or not model_info.get("loaded"):
                    return json.dumps(
                        {
                            "ok": False,
                            "error_code": str(model_info.get("error_code") or "model_load_failed"),
                            "error": str(model_info.get("error") or "Failed to load local GGUF model"),
                        }
                    )

                llama_srv = LocalLlamaHttpServer(
                    backend,
                    model_id=model_id,
                    default_max_tokens=256,
                    max_tokens_cap=512,
                    min_output_reserve=64,
                    default_enable_thinking=False,
                )
                llama_port = llama_srv.start()

            home = Path(home_dir)
            home.mkdir(parents=True, exist_ok=True)
            workspace = home / "workspace"
            workspace.mkdir(parents=True, exist_ok=True)

            # Env contract BEFORE importing Hermes (it reads HERMES_HOME etc. at import time).
            env_info = prepare_mobile_environment(
                str(home), source_dir, native_lib_dir, apk_path, tmp_dir,
                llama_token=llama_srv.token if llama_srv is not None else None,
            )

            hermes_token = secrets.token_urlsafe(32)
            local_base_url = f"http://127.0.0.1:{llama_port}/v1" if llama_srv is not None else ""
            os.environ["HERMES_DASHBOARD_SESSION_TOKEN"] = hermes_token

            # Create on first run, then merge only Ares-managed keys; the user's model/provider,
            # toolsets and other providers persist. Fresh installs default to the local model.
            # Plugins shipped inside the runtime archive (ares_plugins/, e.g. ares_phone) are
            # installed under $HERMES_HOME/plugins and enabled through plugins.enabled.
            from ares_local_runtime.mobile_config import write_runtime_config

            config_info = write_runtime_config(
                home,
                local_base_url=local_base_url,
                local_api_key=llama_srv.token if llama_srv is not None else "",
                model_id=model_id,
                context_length=int(model_info.get("n_ctx", safe_ctx)),
                supports_tools=supports_tools,
                workspace=workspace,
                bundled_plugins_root=None if sys.platform == "ios" else Path(source_dir) / "ares_plugins",
                local_model_available=llama_srv is not None,
            )

            if sys.platform == "ios":
                from ares_local_runtime.ios_policy import install
                install(home, Path(source_dir))

            import uvicorn
            import hermes_cli.web_server as web_server

            # Ares-owned instrumentation of the standalone /bg worker body.
            # It reads the route already captured on the parent session and
            # settles in finally; the parent-owned Hermes fork is not modified.
            clear_side_agent_work()
            install_side_agent_tracking()

            # Always rotate the session token per start so prior clients are revoked.
            web_server._SESSION_TOKEN = hermes_token
            web_server.app.state.bound_host = "127.0.0.1"
            web_server.app.state.auth_required = False
            web_server.app.state.initial_profile = ""

            def _is_model_ready() -> bool:
                try:
                    current_backend = _RUNTIME_STATE.get("backend")
                    return bool(current_backend is not None and current_backend.model_info().get("loaded"))
                except Exception:
                    return False

            guarded_app = MobileHermesAsgiApp(
                web_server.app,
                session_token=hermes_token,
                runtime_ready_fn=lambda: True,
                model_ready_fn=_is_model_ready,
                active_work_fn=active_background_work,
            )

            sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            sock.bind(("127.0.0.1", 0))
            sock.listen(32)
            hermes_port = int(sock.getsockname()[1])

            config = uvicorn.Config(
                guarded_app,
                host="127.0.0.1",
                port=hermes_port,
                lifespan="on",
                ws="websockets",
                http="h11",
                log_level="warning",
                log_config=None,
            )
            server = uvicorn.Server(config)
            started_evt = threading.Event()
            err_box: list[str] = []

            def _runner() -> None:
                async def _serve() -> None:
                    orig_startup = server.startup

                    async def _wrapped_startup(sockets=None):
                        await orig_startup(sockets=sockets)
                        started_evt.set()

                    server.startup = _wrapped_startup  # type: ignore[method-assign]
                    await server.serve(sockets=[sock])

                try:
                    asyncio.run(_serve())
                except BaseException as exc:
                    err_box.append(f"{type(exc).__name__}: {exc}")
                    started_evt.set()
                finally:
                    try:
                        sock.close()
                    except OSError:
                        pass

            thread = threading.Thread(target=_runner, name="ares-local-hermes-uvicorn", daemon=True)
            thread.start()
            if not started_evt.wait(timeout=45.0):
                if llama_srv is not None:
                    llama_srv.stop()
                if backend is not None:
                    backend.unload()
                return json.dumps(
                    {"ok": False, "error_code": "startup_timeout", "error": "Local Hermes startup timed out"}
                )
            if err_box:
                if llama_srv is not None:
                    llama_srv.stop()
                if backend is not None:
                    backend.unload()
                return json.dumps({"ok": False, "error_code": "startup_failed", "error": err_box[0]})

            if env_info.get("python_cli_ready"):
                threading.Thread(target=run_python_cli_selftest, args=(str(home),),
                                 name="ares-python-cli-selftest", daemon=True).start()

            _RUNTIME_STATE.update(
                {
                    "server": server,
                    "thread": thread,
                    "backend": backend,
                    "llama_srv": llama_srv,
                    "port": hermes_port,
                    "token": hermes_token,
                    "model_id": model_id,
                    "model_path": model_path,
                    "home_dir": str(home),
                    "source_dir": source_dir,
                    "draft_model_path": draft_model_path,
                    "n_ctx": int(model_info.get("n_ctx", safe_ctx)),
                    "n_threads": int(model_info.get("n_threads", safe_threads)),
                }
            )
            return json.dumps(
                {
                    "ok": True,
                    "pid": os.getpid(),
                    "port": hermes_port,
                    "token": hermes_token,
                    "model_id": model_id,
                    "model_loaded": bool(model_info.get("loaded")),
                    "speculative_enabled": bool(model_info.get("speculative_enabled")),
                    "speculative_type": str(model_info.get("speculative_type") or ""),
                    "speculative_n_max": int(model_info.get("speculative_n_max", 0)),
                    "n_ctx": int(model_info.get("n_ctx", safe_ctx)),
                    "n_threads": int(model_info.get("n_threads", safe_threads)),
                    "python_cli_ready": env_info.get("python_cli_ready", False),
                    "python_cli_error": env_info.get("python_cli_error", ""),
                    "config_created": bool(config_info.get("created")),
                    "config_migrated_legacy_v1": bool(config_info.get("migrated_legacy_v1")),
                    "default_provider": config_info.get("default_provider", ""),
                    "mem_kb": read_proc_memory_kb(),
                }
            )
        except BaseException as exc:
            if llama_srv is not None:
                try:
                    llama_srv.stop()
                except Exception:
                    pass
            if backend is not None:
                try:
                    backend.unload()
                except Exception:
                    pass
            return json.dumps(
                {
                    "ok": False,
                    "error_code": type(exc).__name__,
                    "error": str(exc),
                    "traceback_tail": traceback.format_exc().splitlines()[-8:],
                }
            )


def _stop_locked() -> dict[str, Any]:
    # A runtime incarnation must not leave its Ares-owned side-agent ledger
    # behind for the next token/port incarnation, even after an unclean stop.
    clear_side_agent_work()
    server = _RUNTIME_STATE.get("server")
    thread = _RUNTIME_STATE.get("thread")
    llama_srv = _RUNTIME_STATE.get("llama_srv")
    backend = _RUNTIME_STATE.get("backend")
    if server is None and llama_srv is None and backend is None:
        _RUNTIME_STATE.clear()
        return {"ok": True, "was_running": False, "pid": os.getpid()}

    t0 = time.monotonic()
    if server is not None:
        server.should_exit = True
    if llama_srv is not None:
        try:
            llama_srv.stop()
        except Exception:
            pass
    if thread is not None:
        thread.join(timeout=15.0)
    alive = bool(thread is not None and thread.is_alive())
    if backend is not None:
        try:
            backend.unload()
        except Exception:
            pass
    _RUNTIME_STATE.clear()
    return {
        "ok": not alive,
        "was_running": True,
        "stopped_cleanly": not alive,
        "elapsed_ms": int((time.monotonic() - t0) * 1000),
        "pid": os.getpid(),
        "mem_kb": read_proc_memory_kb(),
    }


def stop_local_hermes() -> str:
    """Cooperatively stop Hermes dashboard, local llama HTTP server, and unload JNI model."""
    with _RUNTIME_LOCK:
        return json.dumps(_stop_locked())


def unload_local_model(reason: str = "background") -> str:
    """Release ONLY the native llama.cpp weights/KV cache; Hermes and its loopback servers stay up.

    The local model is foreground-only. Cloud-provider turns, cron and other background work keep
    running in this process (under the foreground service); a local-model request meanwhile gets
    the llama server's authenticated ``503 not_loaded`` until :func:`ensure_local_model_loaded`.
    The native layer cancels and waits for any in-flight generation under its lifecycle mutex.
    """
    with _RUNTIME_LOCK:
        backend = _RUNTIME_STATE.get("backend")
        if backend is None:
            return json.dumps({"ok": True, "was_loaded": False, "reason": reason, "pid": os.getpid()})
        try:
            was_loaded = bool(backend.model_info().get("loaded"))
        except Exception:
            was_loaded = False
        result: dict[str, Any] = {}
        if was_loaded:
            try:
                result = backend.unload() or {}
            except Exception as exc:
                return json.dumps({"ok": False, "error_code": type(exc).__name__, "error": str(exc), "reason": reason})
        return json.dumps(
            {
                "ok": bool(result.get("ok", True)),
                "was_loaded": was_loaded,
                "reason": reason,
                "hermes_running": _RUNTIME_STATE.get("server") is not None,
                "pid": os.getpid(),
                "mem_kb": read_proc_memory_kb(),
            }
        )


def ensure_local_model_loaded(model_path: str = "") -> str:
    """Load the pinned local model on demand. No-op if already loaded."""
    with _RUNTIME_LOCK:
        if model_path and not _RUNTIME_STATE.get("model_path"):
            _RUNTIME_STATE["model_path"] = model_path
        return json.dumps(_ensure_local_model_loaded_locked())


def unload_model_for_memory_pressure() -> str:
    """Android onTrimMemory: release the native model only; Hermes keeps serving cloud work."""
    result = json.loads(unload_local_model("trim_memory"))
    return json.dumps(result)


def get_runtime_status() -> str:
    """Return non-secret runtime health & memory metrics (NEVER includes tokens)."""
    with _RUNTIME_LOCK:
        server = _RUNTIME_STATE.get("server")
        backend = _RUNTIME_STATE.get("backend")
        try:
            model_info = backend.model_info() if backend is not None else {"loaded": False}
        except Exception:
            model_info = {"loaded": False}
        running = server is not None
        loaded = bool(model_info.get("loaded", False))
        port = int(_RUNTIME_STATE.get("port", 0)) if running else 0
        model_id = str(_RUNTIME_STATE.get("model_id", "")) if running else ""
        n_ctx = int(model_info.get("n_ctx", _RUNTIME_STATE.get("n_ctx", 0)) or 0) if loaded else 0
        n_threads = int(model_info.get("n_threads", _RUNTIME_STATE.get("n_threads", 0)) or 0) if loaded else 0
    return json.dumps(
        {
            "ok": True,
            "running": running,
            "hermes_running": running,
            "model_loaded": loaded,
            "port": port,
            "model_id": model_id,
            "n_ctx": n_ctx,
            "n_threads": n_threads,
            "pid": os.getpid(),
            "network_enabled": True,
            "offline_guard_active": False,
            "python_cli_ready": bool(_ENV_STATE.get("python_cli_ready", False)),
            "python_cli_error": str(_ENV_STATE.get("python_cli_error", "")),
            "python_cli_selftest": _ENV_STATE.get("python_cli_selftest"),
            "mem_kb": read_proc_memory_kb(),
        }
    )
