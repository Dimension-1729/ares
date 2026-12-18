"""Persistent, merge-only Hermes ``config.yaml`` management for the embedded Android runtime.

The mobile V1 profile rewrote ``config.yaml`` on every start (text-only, zero tools, local only).
The full runtime instead creates the file once and afterwards only refreshes the keys Ares owns:

* ``providers.ares-local`` — the on-device llama.cpp server (loopback URL/port and per-start bearer
  change every start, so this entry is replaced wholesale);
* ``terminal.cwd`` — the app-private workspace;
* ``dashboard.turn_isolation: false`` — no subprocess turn isolation in the embedded process;
* ``local_runtime.enabled: false`` — Hermes' desktop llama-server supervisor cannot run on Android.

Everything else (``model.default``/``model.provider``, other providers, toolsets, fallback chains,
comments) is the user's and is preserved byte-for-byte where ruamel's round-trip allows.
Credentials live in ``$HERMES_HOME/.env`` / ``auth.json`` and are never touched here.
"""

from __future__ import annotations

import os
import time
from pathlib import Path
from typing import Any, MutableMapping

MANAGED_PROVIDER_KEY = "ares-local"
DEFAULT_LOCAL_MODEL_ID = "qwen3-0.6b-q8_0"
CONFIG_NAME = "config.yaml"


def managed_provider_entry(*, local_base_url: str, local_api_key: str, model_id: str,
                           context_length: int) -> dict[str, Any]:
    """The ``providers.ares-local`` entry. No ``name`` key: Hermes uses ``name`` as the provider id."""
    return {
        "base_url": local_base_url,
        "api_key": local_api_key,
        "api_mode": "chat_completions",
        "model": model_id,
        "context_length": int(context_length),
    }


def _is_loopback_url(url: Any) -> bool:
    s = str(url or "").strip().lower()
    for prefix in ("http://127.", "http://localhost", "http://[::1]"):
        if s.startswith(prefix):
            return True
    return False


def is_legacy_v1_profile(cfg: MutableMapping[str, Any], model_id: str) -> bool:
    """True only for the exact shape the V1 runtime rewrote on every start.

    That file was wholly Ares-owned (custom provider at a loopback port that no longer exists,
    ``platform_toolsets.cli: []``). A user's own custom loopback endpoint or tool choice is not it.
    """
    model = cfg.get("model")
    toolsets = cfg.get("platform_toolsets")
    if not isinstance(model, MutableMapping) or not isinstance(toolsets, MutableMapping):
        return False
    return (
        str(model.get("provider") or "") == "custom"
        and str(model.get("default") or "") == model_id
        and _is_loopback_url(model.get("base_url"))
        and isinstance(toolsets.get("cli"), list)
        and toolsets.get("cli") == []
        and set(toolsets.keys()) == {"cli"}
    )


def _ensure_map(parent: MutableMapping[str, Any], key: str, factory) -> MutableMapping[str, Any]:
    value = parent.get(key)
    if not isinstance(value, MutableMapping):
        value = factory()
        parent[key] = value
    return value


def _merge_local_model_gate(cfg: MutableMapping[str, Any], *, model_id: str, context_length: int,
                            supports_tools: bool, previous_context_length: Any, map_factory) -> None:
    """Declare the selected on-device model's tool capability and real window.

    Qwen3 carries ``supports_tools: false`` and uses the embedded zero-tool floor;
    Qwen4 carries ``supports_tools: true`` with its 64K tool-capable window. Cloud
    models retain the profile's normal tool surface in either case.
    ``model.context_length`` describes the *default* model only, so it is pinned
    while the default is the on-device model, and a stale value Ares wrote earlier
    (equal to the previous managed window) is removed once the user picks a cloud default.
    """
    overrides = _ensure_map(cfg, "model_overrides", map_factory)
    per_provider = _ensure_map(overrides, MANAGED_PROVIDER_KEY, map_factory)
    entry = _ensure_map(per_provider, model_id, map_factory)
    entry["supports_tools"] = bool(supports_tools)
    entry["context_window"] = int(context_length)

    model = cfg.get("model")
    if not isinstance(model, MutableMapping):
        return
    is_local_default = (str(model.get("provider") or "") == MANAGED_PROVIDER_KEY
                        and str(model.get("default") or "") == model_id)
    if is_local_default:
        model["context_length"] = int(context_length)
    elif ("context_length" in model and previous_context_length is not None
          and model.get("context_length") == previous_context_length):
        del model["context_length"]


def _enable_plugins(cfg: MutableMapping[str, Any], names: list[str], map_factory) -> None:
    """Append bundled plugins to ``plugins.enabled``; a user's ``plugins.disabled`` entry wins."""
    if not names:
        return
    plugins = _ensure_map(cfg, "plugins", map_factory)
    disabled = plugins.get("disabled")
    disabled_names = {d for d in disabled if isinstance(d, str)} if isinstance(disabled, list) else set()
    enabled = plugins.get("enabled")
    if not isinstance(enabled, list):
        enabled = []
        plugins["enabled"] = enabled
    for name in names:
        if name not in disabled_names and name not in enabled:
            enabled.append(name)


def merge_managed_config(cfg: MutableMapping[str, Any] | None, *, local_base_url: str, local_api_key: str,
                         model_id: str, context_length: int, workspace: str,
                         supports_tools: bool = False,
                         map_factory=dict, enable_plugins: list[str] | None = None,
                         local_model_available: bool = True,
                         ) -> tuple[MutableMapping[str, Any], dict[str, Any]]:
    """Apply the managed keys to ``cfg`` in place (a new map when ``cfg`` is None).

    Returns ``(cfg, info)``; ``info`` is non-secret.
    """
    created = cfg is None
    if cfg is None:
        cfg = map_factory()
        if local_model_available:
            model = map_factory()
            model["provider"] = MANAGED_PROVIDER_KEY
            model["default"] = model_id
            cfg["model"] = model

    migrated = False
    raw_existing_model = cfg.get("model")
    if (not created and isinstance(raw_existing_model, MutableMapping)
            and str(raw_existing_model.get("provider") or "") == MANAGED_PROVIDER_KEY):
        # The single managed local provider exposes whichever allow-listed model
        # the user selected in Ares. Cloud defaults remain untouched.
        raw_existing_model["default"] = model_id
    if local_model_available and not created and is_legacy_v1_profile(cfg, model_id):
        model = map_factory()
        model["provider"] = MANAGED_PROVIDER_KEY
        model["default"] = model_id
        cfg["model"] = model
        del cfg["platform_toolsets"]
        migrated = True

    if local_model_available:
        current_model = cfg.get("model")
        if not isinstance(current_model, MutableMapping):
            current_model = map_factory()
            cfg["model"] = current_model
        # A cloud-only fresh profile has no route. The first explicit local
        # download/import selects Qwen; an existing cloud/local choice is never replaced.
        if not str(current_model.get("provider") or "") and not str(current_model.get("default") or ""):
            current_model["provider"] = MANAGED_PROVIDER_KEY
            current_model["default"] = model_id

    providers = _ensure_map(cfg, "providers", map_factory)
    previous = providers.get(MANAGED_PROVIDER_KEY)
    previous_ctx = previous.get("context_length") if isinstance(previous, MutableMapping) else None
    if local_model_available:
        entry = map_factory()
        for k, v in managed_provider_entry(local_base_url=local_base_url, local_api_key=local_api_key,
                                           model_id=model_id, context_length=context_length).items():
            entry[k] = v
        providers[MANAGED_PROVIDER_KEY] = entry
    else:
        # No listener or credentials exist without a GGUF. Keeping this entry would
        # advertise a dead local route and could silently error as the default.
        providers.pop(MANAGED_PROVIDER_KEY, None)
        selected = cfg.get("model")
        if isinstance(selected, MutableMapping) and selected.get("provider") == MANAGED_PROVIDER_KEY:
            for key in ("provider", "default", "context_length", "base_url"):
                selected.pop(key, None)

    _ensure_map(cfg, "terminal", map_factory)["cwd"] = str(workspace)
    _ensure_map(cfg, "dashboard", map_factory)["turn_isolation"] = False
    _ensure_map(cfg, "local_runtime", map_factory)["enabled"] = False
    if local_model_available:
        _merge_local_model_gate(cfg, model_id=model_id, context_length=context_length,
                                supports_tools=supports_tools, previous_context_length=previous_ctx,
                                map_factory=map_factory)
    _enable_plugins(cfg, list(enable_plugins or []), map_factory)

    raw_model = cfg.get("model")
    model_cfg: MutableMapping[str, Any] = raw_model if isinstance(raw_model, MutableMapping) else {}
    info = {
        "created": created,
        "migrated_legacy_v1": migrated,
        "managed_provider": MANAGED_PROVIDER_KEY,
        "default_provider": str(model_cfg.get("provider") or ""),
        "default_model": str(model_cfg.get("default") or ""),
    }
    return cfg, info


def _yaml():
    from ruamel.yaml import YAML

    y = YAML(typ="rt")
    y.preserve_quotes = True
    y.width = 4096
    y.indent(mapping=2, sequence=4, offset=2)
    return y


def _atomic_write_private(path: Path, text: str) -> None:
    tmp = path.with_name(f".{path.name}.tmp-{os.getpid()}")
    fd = os.open(str(tmp), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(text)
            fh.flush()
            os.fsync(fh.fileno())
        os.chmod(str(tmp), 0o600)
        os.replace(str(tmp), str(path))
    except BaseException:
        try:
            os.unlink(str(tmp))
        except OSError:
            pass
        raise


BUNDLE_MARKER = ".ares-bundled-sha256"


def _plugin_files(src: Path) -> list[Path]:
    return sorted(p for p in src.rglob("*")
                  if p.is_file() and not p.is_symlink() and "__pycache__" not in p.parts)


def _tree_digest(src: Path) -> str:
    import hashlib

    h = hashlib.sha256()
    for p in _plugin_files(src):
        rel = p.relative_to(src).as_posix().encode()
        data = p.read_bytes()
        h.update(len(rel).to_bytes(4, "big") + rel + len(data).to_bytes(8, "big") + data)
    return h.hexdigest()


def install_bundled_plugins(home: Path | str, bundled_root: Path | str | None) -> list[str]:
    """Copy each ``<bundled_root>/<name>/plugin.yaml`` plugin to ``$HERMES_HOME/plugins/<name>``.

    Real files (Hermes discovers user plugins by walking the directory; the Chaquopy zip importer
    cannot serve them), replaced atomically when the shipped tree changes, untouched otherwise.
    Returns the installed plugin names (sorted).
    """
    import shutil

    if bundled_root is None:
        return []
    root = Path(bundled_root)
    if not root.is_dir():
        return []
    plugins_dir = Path(home) / "plugins"
    names: list[str] = []
    for src in sorted(p for p in root.iterdir() if p.is_dir() and (p / "plugin.yaml").is_file()):
        digest = _tree_digest(src)
        dest = plugins_dir / src.name
        marker = dest / BUNDLE_MARKER
        if not (marker.is_file() and marker.read_text(encoding="utf-8").strip() == digest):
            plugins_dir.mkdir(parents=True, exist_ok=True)
            staging = plugins_dir / f".{src.name}.staging-{os.getpid()}"
            shutil.rmtree(staging, ignore_errors=True)
            for f in _plugin_files(src):
                out = staging / f.relative_to(src)
                out.parent.mkdir(parents=True, exist_ok=True)
                out.write_bytes(f.read_bytes())
            (staging / BUNDLE_MARKER).write_text(digest, encoding="utf-8")
            if dest.exists() or dest.is_symlink():
                if dest.is_dir() and not dest.is_symlink():
                    shutil.rmtree(dest)
                else:
                    dest.unlink()
            staging.rename(dest)
        names.append(src.name)
    return names


def write_runtime_config(home: Path | str, *, local_base_url: str, local_api_key: str, model_id: str,
                         context_length: int, workspace: Path | str, supports_tools: bool = False,
                         bundled_plugins_root: Path | str | None = None,
                         local_model_available: bool = True) -> dict[str, Any]:
    """Create ``$HERMES_HOME/config.yaml`` on first run, else merge only the managed keys.

    Plugins shipped in the runtime source (``bundled_plugins_root``, the archive's ``ares_plugins``)
    are installed under ``$HERMES_HOME/plugins`` and listed in ``plugins.enabled``.
    """
    from io import StringIO

    from ruamel.yaml.comments import CommentedMap

    home = Path(home)
    home.mkdir(parents=True, exist_ok=True)
    bundled = install_bundled_plugins(home, bundled_plugins_root)
    path = home / CONFIG_NAME
    y = _yaml()
    existing = None
    backup_path = ""
    if path.is_file():
        raw = path.read_text(encoding="utf-8")
        try:
            loaded = y.load(raw) if raw.strip() else None
        except Exception:
            loaded = None
            backup = home / f"config.yaml.unparseable-{int(time.time())}"
            backup.write_text(raw, encoding="utf-8")
            os.chmod(str(backup), 0o600)
            backup_path = str(backup)
        if isinstance(loaded, MutableMapping):
            existing = loaded
        elif loaded is not None and not backup_path:
            backup = home / f"config.yaml.not-a-mapping-{int(time.time())}"
            backup.write_text(raw, encoding="utf-8")
            os.chmod(str(backup), 0o600)
            backup_path = str(backup)

    cfg, info = merge_managed_config(existing, local_base_url=local_base_url, local_api_key=local_api_key,
                                     model_id=model_id, context_length=context_length,
                                     workspace=str(workspace), supports_tools=supports_tools,
                                     map_factory=CommentedMap,
                                     enable_plugins=bundled, local_model_available=local_model_available)
    buf = StringIO()
    y.dump(cfg, buf)
    _atomic_write_private(path, buf.getvalue())
    info["backup_path"] = backup_path
    info["path"] = str(path)
    info["bundled_plugins"] = bundled
    return info
