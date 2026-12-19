"""I/O around core.decide: read usage + config.yaml, apply the decision, persist state/status/events.

Everything is rooted at HERMES_HOME (default ~/.hermes), so a disposable home is a complete test
environment: its own config.yaml, its own plugin-data, and (with source.type=file) mock usage.
"""
from __future__ import annotations

import copy
import fcntl
import ipaddress
import json
import os
import subprocess
import tempfile
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Callable, Optional

from . import core


def _yaml_load(text: str):
    """Safe-load YAML with whichever library this interpreter has: PyYAML in the Hermes venv,
    ruamel.yaml in Hermes's managed 3.14 runtime (which runs the dashboard)."""
    try:
        import yaml
    except ImportError:
        from ruamel.yaml import YAML
        return YAML(typ="safe", pure=True).load(text)
    return yaml.safe_load(text)

UTC = timezone.utc
PLUGIN = "model-booster"
MAX_EVENTS = 500


def hermes_home() -> Path:
    return Path(os.environ.get("HERMES_HOME") or Path.home() / ".hermes").expanduser()


def data_dir(home: Optional[Path] = None) -> Path:
    d = (home or hermes_home()) / "plugin-data" / PLUGIN
    d.mkdir(parents=True, exist_ok=True)
    return d


def _read_json(path: Path, default: Any) -> Any:
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return default


def _write_json(path: Path, data: Any) -> None:
    """Atomic replace, so the dashboard never reads a half-written file."""
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=path.name, suffix=".tmp")
    with os.fdopen(fd, "w") as f:
        json.dump(data, f, indent=2, default=str)
    os.replace(tmp, path)


def load_settings(home: Optional[Path] = None) -> tuple[dict, list[core.Rule]]:
    raw = _read_json(data_dir(home) / "settings.json", None)
    if not isinstance(raw, dict):
        raise ValueError("settings.json missing or invalid")
    settings = {**core.DEFAULT_SETTINGS, **(raw.get("settings") or {})}
    if settings["mode"] not in {"observe", "active"}:
        raise ValueError("settings.mode must be 'observe' or 'active'")
    settings["source"] = raw.get("source") or {"type": "quota-page"}
    settings["hermes_bin"] = raw.get("hermes_bin") or "hermes"
    core.validate_settings(settings)
    return settings, core.parse_rules(raw.get("rules") or [])


def load_state(home: Optional[Path] = None) -> dict:
    st = _read_json(data_dir(home) / "state.json", {})
    return st if isinstance(st, dict) else {}


def is_paused(home: Optional[Path] = None) -> bool:
    control = _read_json(data_dir(home) / "control.json", {})
    return bool(control.get("paused")) if isinstance(control, dict) else False


def set_paused(paused: bool, home: Optional[Path] = None) -> None:
    _write_json(data_dir(home) / "control.json",
                {"paused": paused, "changed_at": datetime.now(UTC).isoformat()})


def append_event(event: dict, home: Optional[Path] = None) -> None:
    """Appends one event, keeping the newest MAX_EVENTS.

    Writers (the scheduled run and dashboard actions) take one lock and
    replace the file atomically, so two appends never lose each other's line
    and a reader never sees a half-written file.
    """
    path = data_dir(home) / "events.jsonl"
    with open(str(path) + ".lock", "a+") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        try:
            lines = path.read_text().splitlines() if path.exists() else []
            lines.append(json.dumps(event, default=str))
            fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=".events-", suffix=".tmp")
            try:
                with os.fdopen(fd, "w") as out:
                    out.write("\n".join(lines[-MAX_EVENTS:]) + "\n")
                    out.flush()
                    os.fsync(out.fileno())
                os.replace(tmp, path)
            except BaseException:
                try:
                    os.unlink(tmp)
                except OSError:
                    pass
                raise
        finally:
            fcntl.flock(lock, fcntl.LOCK_UN)


def read_events(limit: int = 50, home: Optional[Path] = None) -> list[dict]:
    path = data_dir(home) / "events.jsonl"
    out = []
    for line in (path.read_text().splitlines() if path.exists() else [])[-limit:]:
        try:
            out.append(json.loads(line))
        except ValueError:
            continue
    return list(reversed(out))


def _origin(url: str) -> tuple[str, str, Optional[int]]:
    parts = urllib.parse.urlsplit(url)
    default = {"http": 80, "https": 443}.get(parts.scheme.lower())
    return parts.scheme.lower(), (parts.hostname or "").lower(), parts.port or default


def token_url_allowed(url: str) -> bool:
    """HTTPS anywhere, or plain HTTP only to this machine's loopback."""
    try:
        scheme, host, _ = _origin(url)
    except ValueError:
        return False
    if scheme == "https" and host:
        return True
    # urlsplit normalises away some controls. Do not let that turn malformed
    # plain-HTTP authorities into a trusted loopback endpoint. Scoped IPv6
    # and escaped/numeric-shorthand hosts are not intended loopback literals.
    if scheme != "http" or any(ord(c) <= 32 or ord(c) == 127 or c == "\\" for c in url):
        return False
    if host == "localhost":
        return True
    if "%" in host:
        return False
    try:
        return ipaddress.ip_address(host).is_loopback
    except ValueError:
        return False


class _SameOriginAuthRedirects(urllib.request.HTTPRedirectHandler):
    """Follows redirects, but drops Authorization when one leaves the original
    origin (scheme, host and port), and never sends it on a downgrade."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new = super().redirect_request(req, fp, code, msg, headers, newurl)
        if new is None:
            return None
        if _origin(newurl) != _origin(req.full_url) or not token_url_allowed(newurl):
            for name in list(new.headers):
                if name.lower() == "authorization":
                    del new.headers[name]
            new.unredirected_hdrs.pop("Authorization", None)
        return new


# ── usage source ─────────────────────────────────────────────────────────────────────────────

def fetch_usage(source: dict, home: Path) -> core.Snapshot:
    try:
        if source.get("type") == "file":
            payload = json.loads(Path(source["path"]).expanduser().read_text())
        else:
            url = source.get("url") or "http://127.0.0.1:8644/api/quota"
            headers = {}
            token_file = Path(source.get("token_file") or home / "quota-page" / "api-token").expanduser()
            if token_file.exists():
                # The token only ever travels over HTTPS or to this machine.
                if not token_url_allowed(url):
                    raise ValueError("refusing to send the quota token over plain HTTP to another host")
                headers["Authorization"] = "Bearer " + token_file.read_text().strip()
            req = urllib.request.Request(url, headers=headers)
            opener = urllib.request.build_opener(_SameOriginAuthRedirects())
            with opener.open(req, timeout=int(source.get("timeout", 90))) as r:
                payload = json.loads(r.read(4_000_000))
    except Exception as e:  # noqa: BLE001 - any read failure is "no data", never zero quota
        return core.Snapshot({}, None, ok=False, error=f"{type(e).__name__}: {e}"[:300])
    return core.parse_quota_payload(payload)


# ── config.yaml ──────────────────────────────────────────────────────────────────────────────

def read_config(home: Path) -> dict:
    try:
        data = _yaml_load((home / "config.yaml").read_text()) or {}
    except Exception:  # noqa: BLE001 - OSError or any YAML library's parse error: unreadable
        return {}
    return data if isinstance(data, dict) else {}


def current_model(cfg: dict) -> Any:
    return copy.deepcopy(cfg.get("model"))


def current_overrides(cfg: dict) -> Optional[dict]:
    ro = (cfg.get("agent") or {}).get("reasoning_overrides")
    return copy.deepcopy(ro) if isinstance(ro, dict) else None


class ConfigWriter:
    """Writes through the Hermes CLI (`hermes config set`), the supported config.yaml writer."""

    def __init__(self, home: Path, hermes_bin: str):
        self.home, self.bin = home, hermes_bin

    def _set(self, key: str, value: Any) -> None:
        env = {**os.environ, "HERMES_HOME": str(self.home)}
        proc = subprocess.run([self.bin, "config", "set", "--force", key, json.dumps(value)],
                              env=env, capture_output=True, text=True, timeout=60)
        if proc.returncode != 0:
            raise RuntimeError(f"hermes config set {key} failed: {(proc.stderr or proc.stdout)[-300:]}")

    def set_model(self, model: dict) -> None:
        self._set("model", model)
        if not core.models_equal(current_model(read_config(self.home)), model):
            raise RuntimeError("config.yaml model section did not read back as written")

    def set_overrides(self, overrides: dict) -> None:
        self._set("agent.reasoning_overrides", overrides)


def _overrides_with(base: Optional[dict], name: str, effort: str) -> dict:
    out = dict(base or {})
    out[name] = effort
    return out


def _label(model: Any) -> str:
    if not isinstance(model, dict):
        return str(model)
    return f"{model.get('provider')}/{model.get('default') or model.get('model')}"


# ── tick ─────────────────────────────────────────────────────────────────────────────────────

class Busy(Exception):
    pass


def tick(now: Optional[datetime] = None, home: Optional[Path] = None,
         writer_factory: Callable[[Path, str], ConfigWriter] = ConfigWriter) -> dict:
    """One evaluation. Returns the status dict (also written to status.json)."""
    home = home or hermes_home()
    now = now or datetime.now(UTC)
    ddir = data_dir(home)
    lock = open(ddir / "tick.lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        lock.close()
        raise Busy("another tick is running") from None
    try:
        return _tick_locked(now, home, writer_factory)
    finally:
        fcntl.flock(lock, fcntl.LOCK_UN)
        lock.close()


def _tick_locked(now: datetime, home: Path, writer_factory) -> dict:
    state = load_state(home)
    state["paused"] = is_paused(home)
    error = ""
    try:
        settings, rules = load_settings(home)
    except (ValueError, TypeError) as e:
        # Broken settings fail safe: observe mode, no rules (an active boost is reverted).
        settings = {**core.DEFAULT_SETTINGS, "mode": "observe", "source": {}, "hermes_bin": "hermes"}
        rules, error = [], f"settings: {e}"
        try:
            raw = _read_json(data_dir(home) / "settings.json", {})
            settings["hermes_bin"] = raw.get("hermes_bin") or "hermes"
        except AttributeError:
            pass
    snap = fetch_usage(settings.get("source", {}), home) if rules else None
    cfg = read_config(home)
    model_now = current_model(cfg)
    state["skip"] = core.prune_skip(state.get("skip", {}), now)
    writer = writer_factory(home, settings["hermes_bin"])
    recovered = False
    if not core.active_is_valid(state):
        error, recovered = _recover_corrupt_state(state, cfg, writer), True

    active = state.get("active")
    # Track how long the boosted window has been missing from otherwise-fresh data.
    if active and snap is not None and core.data_is_fresh(snap, settings, now):
        if active["window_key"] in snap.windows:
            active.pop("missing_since", None)
        elif active["window_key"].split("|", 1)[0] not in snap.providers_failed:
            active.setdefault("missing_since", now.isoformat())

    if recovered:
        decision = core.Decision("none", "recovered from a damaged state.json")
    elif not isinstance(model_now, dict):
        # Unreadable or half-written config.yaml: never start (a None baseline would later be
        # written back as `model: null`) and never abandon (that would forget the baseline).
        decision = core.Decision("none", "config.yaml unreadable or has no model section")
        error = error or "config.yaml unreadable or has no model section"
    elif settings["mode"] == "observe" and active:
        if core.models_equal(model_now, active["applied_model"]):
            decision = core.Decision("revert", "switched to observe mode", end_reason="observe mode")
        else:
            decision = core.Decision("abandon", "main model was changed outside the booster; leaving it alone")
    else:
        decision = core.decide(state, model_now, rules, snap, settings, now)

    # A pause written after this tick read control.json still wins (dashboard race).
    if decision.action in {"start", "switch"} and settings["mode"] == "active" and is_paused(home):
        decision = (core.Decision("none", "paused") if decision.action == "start"
                    else core.Decision("revert", "paused", end_reason="paused"))
    event = {"ts": now.isoformat(), "action": decision.action, "reason": decision.reason,
             "mode": settings["mode"]}
    try:
        if decision.action in {"start", "switch"} and settings["mode"] == "observe":
            event["action"] = "would_" + decision.action
            event["to"] = _label(decision.candidate.rule.model)
        elif decision.action == "start":
            _apply_start(state, decision, model_now, current_overrides(cfg), settings, writer, now, event)
        elif decision.action == "switch":
            _apply_switch(state, decision, current_overrides(cfg), settings, writer, now, event)
        elif decision.action == "revert":
            _apply_revert(state, current_overrides(cfg), writer, event)
        elif decision.action == "abandon":
            _apply_abandon(state, cfg, writer, event)
        elif decision.action == "none" and state.get("active") and settings["mode"] == "active" \
                and isinstance(model_now, dict):
            _heal_effort(state, cfg, writer, event)
    except Exception as e:  # noqa: BLE001 - keep state; the next tick retries the same transition
        error = f"{decision.action} failed: {e}"[:400]
        event["action"] = "error"
        event["reason"] = error

    # Log transitions, and observe-mode "would" decisions only when they change.
    last = state.get("last_logged")
    sig = f"{event['action']}|{event.get('to', '')}"
    if event["action"] not in {"none"} and (not event["action"].startswith("would_") or sig != last):
        append_event(event, home)
        state["last_logged"] = sig
    elif event["action"] == "none" and last and last.startswith("would_"):
        state["last_logged"] = ""

    state["last_tick"] = now.isoformat()
    state["last_decision"] = {"action": event["action"], "reason": event["reason"]}
    state["last_error"] = error
    _write_json(data_dir(home) / "state.json", {k: v for k, v in state.items() if k != "paused"})
    status = build_status(state, settings, rules, snap, read_config(home), now, error)
    _write_json(data_dir(home) / "status.json", status)
    return status


def _apply_start(state, decision, model_now, ro_now, settings, writer, now, event):
    cand = decision.candidate
    effort = cand.rule.effort or settings["effort"]
    # Re-read just before writing: a hand edit since this tick's read must not be overwritten
    # (or snapshotted as a stale baseline). There is no compare-and-set in the CLI, so this
    # narrows the race to the CLI call itself.
    if not core.models_equal(current_model(read_config(writer.home)), model_now):
        raise RuntimeError("config.yaml changed during this tick; not starting")
    baseline = {"model": model_now, "reasoning_overrides": ro_now, "saved_at": now.isoformat()}
    state["baseline"] = baseline
    state["active"] = _active_record(cand, effort, now)
    _save_state(writer.home, state)  # on disk BEFORE writing, so a crash mid-write can still revert
    try:
        writer.set_model(cand.rule.model)
    except Exception:
        # Forget the boost only if config.yaml provably still holds the baseline. Anything else
        # (boosted, normalised by Hermes, unreadable) keeps the baseline so a revert can restore it.
        if core.models_equal(current_model(read_config(writer.home)), model_now):
            state["active"], state["baseline"] = None, None
        raise
    writer.set_overrides(_overrides_with(ro_now, cand.rule.model_name, effort))
    event.update({"from": _label(model_now), "to": _label(cand.rule.model), "effort": effort,
                  "window": cand.window.key, "reset_at": cand.window.reset_at.isoformat()})


def _apply_switch(state, decision, ro_now, settings, writer, now, event):
    cand = decision.candidate
    effort = cand.rule.effort or settings["effort"]
    prev = state["active"]
    old_skip = dict(state["skip"])
    state["skip"][prev["window_key"]] = prev["reset_at"]
    state["active"] = _active_record(cand, effort, now)
    _save_state(writer.home, state)
    try:
        writer.set_model(cand.rule.model)
    except Exception:
        # If the old boosted model is still in place, keep the old record; otherwise the next
        # tick would see a "foreign" model and abandon, leaving Hermes on a boosted model.
        if core.models_equal(current_model(read_config(writer.home)), prev["applied_model"]):
            state["active"], state["skip"] = prev, old_skip
        raise
    ro = _without_entry(ro_now, prev, state["baseline"])
    writer.set_overrides(_overrides_with(ro, cand.rule.model_name, effort))
    event.update({"from": _label(prev["applied_model"]), "to": _label(cand.rule.model),
                  "effort": effort, "window": cand.window.key,
                  "reset_at": cand.window.reset_at.isoformat(), "ended": decision.end_reason})


def _apply_revert(state, ro_now, writer, event):
    prev, baseline = state["active"], state["baseline"]
    writer.set_model(baseline["model"])
    # Undo only our own entry, so overrides the user added during the boost survive.
    writer.set_overrides(_without_entry(ro_now, prev, baseline))
    # Don't re-boost an exhausted/ended window in the same cycle. A pause or observe-mode revert
    # is not about the window, so resuming may boost it again.
    if event.get("reason") not in {"paused", "switched to observe mode"}:
        state.setdefault("skip", {})[prev["window_key"]] = prev["reset_at"]
    event.update({"from": _label(prev["applied_model"]), "to": _label(baseline["model"]),
                  "ended": event["reason"]})
    state["active"], state["baseline"] = None, None


def _heal_effort(state, cfg, writer, event):
    """Re-apply the boost's effort entry if an earlier write failed or something removed it."""
    act = state["active"]
    ro = current_overrides(cfg) or {}
    if ro.get(act["model_name"]) != act["effort"]:
        writer.set_overrides(_overrides_with(ro, act["model_name"], act["effort"]))
        event.update({"action": "heal", "reason": f"restored {act['effort']} effort for {act['model_name']}"})


def _apply_abandon(state, cfg, writer, event):
    """The user changed the main model. Keep their choice; only undo our effort entry."""
    prev, baseline = state["active"], state["baseline"]
    ro = current_overrides(cfg) or {}
    name = prev["model_name"]
    if ro.get(name) == prev["effort"]:
        base_ro = baseline.get("reasoning_overrides") or {}
        if name in base_ro:
            ro[name] = base_ro[name]
        else:
            ro.pop(name, None)
        writer.set_overrides(ro)
    state.setdefault("skip", {})[prev["window_key"]] = prev["reset_at"]
    event.update({"from": _label(prev["applied_model"]), "to": _label(cfg.get("model"))})
    state["active"], state["baseline"] = None, None


def _recover_corrupt_state(state: dict, cfg: dict, writer) -> str:
    """state.json is damaged (hand-edited or truncated). Restore the saved baseline when there is
    one and the config still shows a booster-made model; never guess otherwise."""
    active, baseline = state.get("active"), state.get("baseline")
    msg = "state.json was damaged; "
    base_model = baseline.get("model") if isinstance(baseline, dict) else None
    applied = active.get("applied_model") if isinstance(active, dict) else None
    current = current_model(cfg)
    if isinstance(base_model, dict) and (applied is None or core.models_equal(current, applied)):
        try:
            if not core.models_equal(current, base_model):
                writer.set_model(base_model)
            name = active.get("model_name") if isinstance(active, dict) else None
            ro = current_overrides(cfg) or {}
            if name and name in ro and name not in (baseline.get("reasoning_overrides") or {}):
                ro.pop(name)
                writer.set_overrides(ro)
            msg += "restored the previous main model"
        except Exception as e:  # noqa: BLE001
            return (msg + f"restoring the previous main model failed: {e}")[:400]
    else:
        msg += "no usable baseline, left config.yaml unchanged"
    state["active"], state["baseline"] = None, None
    return msg


def _save_state(home: Path, state: dict) -> None:
    _write_json(data_dir(home) / "state.json", {k: v for k, v in state.items() if k != "paused"})


def _without_entry(ro_now: Optional[dict], prev: dict, baseline: dict) -> dict:
    """Current overrides with the boost's effort entry put back to its baseline value."""
    ro = dict(ro_now or {})
    name = prev["model_name"]
    base_ro = baseline.get("reasoning_overrides") or {}
    if name in base_ro:
        ro[name] = base_ro[name]
    elif ro.get(name) == prev["effort"]:
        ro.pop(name, None)
    return ro


def _active_record(cand: core.Candidate, effort: str, now: datetime) -> dict:
    return {"rule_id": cand.rule.id, "window_key": cand.window.key,
            "reset_at": cand.window.reset_at.isoformat(), "started_at": now.isoformat(),
            "applied_model": copy.deepcopy(cand.rule.model), "model_name": cand.rule.model_name,
            "effort": effort, "remaining_at_start": cand.window.remaining}


def _public_active(active: Optional[dict]) -> Optional[dict]:
    if not active:
        return None
    out = {k: v for k, v in active.items() if k != "applied_model"}
    out["target"] = _label(active["applied_model"])
    return out


def build_status(state, settings, rules, snap, cfg, now, error) -> dict:
    rows = []
    for rule in rules:
        win = snap.windows.get(rule.window_key) if snap else None
        cand, why = core.explain(rule, snap, settings, now, state.get("skip", {})) if snap \
            else (None, "no usage data")
        rows.append({
            "id": rule.id, "provider": rule.provider, "window": rule.window,
            "target": _label(rule.model), "effort": rule.effort or settings["effort"],
            "remaining_percent": win.remaining if win else None,
            "resets_at": win.reset_at.isoformat() if win and win.reset_at else None,
            "eligible": cand is not None, "reason": why,
            "active": bool(state.get("active") and state["active"]["rule_id"] == rule.id),
        })
    active = state.get("active")
    if active and snap is not None:
        win = snap.windows.get(active["window_key"])
        active = {**active, "remaining_percent": win.remaining if win else None}
    baseline = state.get("baseline")
    return {
        "schema": 1, "updated_at": now.isoformat(), "mode": settings["mode"],
        "paused": bool(state.get("paused")), "horizon_hours": settings["horizon_hours"],
        "main_model": _label(cfg.get("model")),
        "active": _public_active(active),
        "baseline_model": _label(baseline["model"]) if baseline else None,
        "usage": {"ok": bool(snap and snap.ok), "fetched_at": snap.fetched_at.isoformat()
                  if snap and snap.fetched_at else None,
                  "fresh": core.data_is_fresh(snap, settings, now), "error": snap.error if snap else ""},
        "last_decision": state.get("last_decision"), "error": error, "rules": rows,
    }
