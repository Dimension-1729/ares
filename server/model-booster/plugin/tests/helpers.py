"""Builders for mock quota-page payloads and disposable Hermes homes."""
from __future__ import annotations

import json
from datetime import datetime, timedelta, timezone
from pathlib import Path

import yaml

UTC = timezone.utc
AEDT = timezone(timedelta(hours=11))
T0 = datetime(2026, 12, 14, 9, 0, tzinfo=UTC)   # 20:00 AEDT

BASE_MODEL = {
    "default": "claude-fable-5-2[1m]",
    "provider": "claude-subscription-directsdk-experimental",
    "base_url": "process://claude-subscription-directsdk-experimental",
    "api_mode": "chat_completions",
}
CODEX_MODEL = {"default": "gpt-6.1-sol-900k", "provider": "openai-codex"}
KIMI_MODEL = {"default": "kimi-k3.1-pro", "provider": "kimi-coding"}

RULES = [
    {"id": "codex-personal", "provider": "openai-codex",
     "window": "Personal (me@example.com) · Weekly", "model": CODEX_MODEL},
    {"id": "kimi-monthly", "provider": "kimi-coding", "window": "Monthly total",
     "require": ["5h limit"], "model": KIMI_MODEL, "priority": 50},
]


def reset_text(at: datetime, now: datetime) -> str:
    left = at - now
    h, m = int(left.total_seconds() // 3600), int(left.total_seconds() % 3600 // 60)
    local = at.astimezone(AEDT)
    return f"resets in {h}h {m}m ({local:%Y-%m-%d %H:%M} AEDT)"


def win(label: str, remaining, reset_at: datetime, now: datetime) -> dict:
    return {"label": label, "remaining_percent": remaining,
            "used_percent": None if remaining is None else 100 - remaining,
            "reset_text": reset_text(reset_at, now)}


def payload(now: datetime, codex=None, kimi=None, kimi5h=100.0, failed=()) -> dict:
    """codex / kimi: (remaining, reset_at) or None to omit the window."""
    provs = []
    cw = [win("Work (work@example.com) · Spend limit", 0.0, now + timedelta(days=6), now)]
    if codex:
        cw.append(win("Personal (me@example.com) · Weekly", codex[0], codex[1], now))
    provs.append({"provider": "openai-codex", "windows": cw,
                  **({"status": "unavailable", "error": "x"} if "openai-codex" in failed else {})})
    kw = [win("5h limit", kimi5h, now + timedelta(hours=3), now)]
    if kimi:
        kw.append(win("Monthly total", kimi[0], kimi[1], now))
    provs.append({"provider": "kimi-coding", "windows": kw})
    return {"fetched_at": now.timestamp(), "providers": provs}


def make_home(root: Path, *, mode="active", rules=RULES, model=None, overrides=None,
              hermes_bin="hermes") -> Path:
    home = root / "hermes-home"
    home.mkdir(parents=True, exist_ok=True)
    cfg = {"model": dict(model or BASE_MODEL), "agent": {"reasoning_effort": "medium"}}
    if overrides is not None:
        cfg["agent"]["reasoning_overrides"] = overrides
    (home / "config.yaml").write_text(yaml.safe_dump(cfg, sort_keys=False))
    ddir = home / "plugin-data" / "model-booster"
    ddir.mkdir(parents=True, exist_ok=True)
    (ddir / "settings.json").write_text(json.dumps({
        "settings": {"mode": mode},
        "source": {"type": "file", "path": str(root / "usage.json")},
        "hermes_bin": hermes_bin, "rules": rules}, indent=2))
    return home


def write_usage(root: Path, data: dict) -> None:
    (root / "usage.json").write_text(json.dumps(data))


def read_cfg(home: Path) -> dict:
    return yaml.safe_load((home / "config.yaml").read_text())
