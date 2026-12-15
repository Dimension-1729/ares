"""Pure decision logic for the model booster. No I/O, no clock: every function takes ``now``.

Vocabulary
- window: one quota meter (provider slug + label) with remaining %, and an absolute reset time.
- rule: maps one window to a Hermes main-model section to promote while that window is "expiring".
- expiring: reset is within ``horizon_hours`` (24 h) and enough quota remains to be worth using.
- boost: the period during which a rule's model is the main model. It ends when the window resets,
  is exhausted, disappears, the rule goes away, the user pauses, or the user changes the model.
"""
from __future__ import annotations

import math
import re
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Any, Optional

UTC = timezone.utc

# Abbreviations the quota page prints. Fixed offsets, so no DST guessing is needed.
TZ_ABBREV = {"AEDT": 11, "AEST": 10, "ACDT": 10.5, "ACST": 9.5, "AWST": 8, "UTC": 0, "GMT": 0}
_ABS_RE = re.compile(r"\((\d{4}-\d{2}-\d{2}) (\d{2}):(\d{2}) ([A-Z]{3,4})\)")
_ISO_RE = re.compile(r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:\d{2}))")
# Units spelled out explicitly: "mo"/"months" must never be read as minutes.
_UNIT = r"(?:days?|d|hours?|hrs?|h|minutes?|mins?|m)\b"
_REL_RE = re.compile(r"resets in((?:\s*\d+\s*" + _UNIT + r")+)", re.I)
_REL_PART = re.compile(r"(\d+)\s*(" + _UNIT + r")", re.I)
VALID_EFFORTS = {"minimal", "low", "medium", "high", "xhigh", "max", "ultra"}
NUMERIC_SETTINGS = ("horizon_hours", "min_start_remaining", "exhausted_at", "min_minutes_left",
                    "max_data_age_minutes", "reset_jump_minutes", "missing_grace_minutes")

DEFAULT_SETTINGS: dict[str, Any] = {
    "mode": "observe",            # observe = log decisions only; active = write config.yaml
    "horizon_hours": 24,          # boost windows that reset within this many hours
    "min_start_remaining": 5.0,   # % remaining needed to START a boost
    "exhausted_at": 1.0,          # % remaining at or below which a boost ENDS (hysteresis)
    "min_minutes_left": 15,       # don't start a boost that would last less than this
    "max_data_age_minutes": 20,   # older usage data cannot start a boost
    "reset_jump_minutes": 60,     # reset time moving later by this much = the window reset
    "missing_grace_minutes": 30,  # a boosted window missing from fresh data this long ends the boost
    "effort": "high",
}


@dataclass(frozen=True)
class Window:
    provider: str
    label: str
    remaining: Optional[float]      # None = unknown
    reset_at: Optional[datetime]    # None = unknown

    @property
    def key(self) -> str:
        return f"{self.provider}|{self.label}"


@dataclass
class Snapshot:
    windows: dict[str, Window]
    fetched_at: Optional[datetime]
    ok: bool = True
    error: str = ""
    providers_failed: set[str] = field(default_factory=set)


@dataclass
class Rule:
    id: str
    provider: str                     # quota slug
    window: str                       # exact window label
    model: dict[str, Any]             # full replacement for config.yaml `model:` section
    require: list[str] = field(default_factory=list)  # other labels (same provider) that must have quota
    effort: Optional[str] = None
    priority: int = 100
    enabled: bool = True

    @property
    def window_key(self) -> str:
        return f"{self.provider}|{self.window}"

    @property
    def model_name(self) -> str:
        return str(self.model.get("default") or self.model.get("model") or "")


@dataclass
class Candidate:
    rule: Rule
    window: Window
    hours_left: float


@dataclass
class Decision:
    action: str                       # none | start | switch | revert | abandon
    reason: str
    candidate: Optional[Candidate] = None
    end_reason: str = ""


# ── parsing ──────────────────────────────────────────────────────────────────────────────────

def parse_reset(text: Any, fetched_at: Optional[datetime]) -> Optional[datetime]:
    """Absolute reset time from a quota-page ``reset_text``; None when it cannot be known."""
    if not isinstance(text, str) or not text:
        return None
    m = _ABS_RE.search(text)
    if m and m.group(4) in TZ_ABBREV:
        date, hh, mm, tz = m.groups()
        try:
            naive = datetime.strptime(f"{date} {hh}:{mm}", "%Y-%m-%d %H:%M")
        except ValueError:
            return None
        return naive.replace(tzinfo=timezone(timedelta(hours=TZ_ABBREV[tz]))).astimezone(UTC)
    m = _ISO_RE.search(text)
    if m:
        try:
            return datetime.fromisoformat(m.group(1).replace("Z", "+00:00")).astimezone(UTC)
        except ValueError:
            return None
    m = _REL_RE.search(text)
    if m and fetched_at is not None:
        delta = timedelta()
        for num, unit in _REL_PART.findall(m.group(1)):
            first = unit[0].lower()
            delta += {"d": timedelta(days=int(num)), "h": timedelta(hours=int(num)),
                      "m": timedelta(minutes=int(num))}[first]
        return fetched_at + delta
    return None


def _percent(value: Any) -> Optional[float]:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    if not math.isfinite(value):
        return None
    return max(0.0, min(100.0, float(value)))


def _fetched_at(value: Any) -> Optional[datetime]:
    if isinstance(value, bool):
        return None
    if isinstance(value, (int, float)) and math.isfinite(value) and value > 0:
        return datetime.fromtimestamp(value / 1000 if value > 1e11 else value, UTC)
    if isinstance(value, str):
        try:
            dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
        except ValueError:
            return None
        return dt if dt.tzinfo else dt.replace(tzinfo=UTC)
    return None


def parse_quota_payload(payload: Any) -> Snapshot:
    """Quota-page ``/api/quota`` JSON → Snapshot. Malformed rows are skipped, never zero-filled."""
    if not isinstance(payload, dict) or not isinstance(payload.get("providers"), list):
        return Snapshot({}, None, ok=False, error="payload has no providers list")
    fetched = _fetched_at(payload.get("fetched_at"))
    windows: dict[str, Window] = {}
    failed: set[str] = set()
    for prov in payload["providers"]:
        if not isinstance(prov, dict) or not isinstance(prov.get("provider"), str):
            continue
        slug = prov["provider"]
        if prov.get("status") in {"unavailable", "error"} or prov.get("error"):
            failed.add(slug)
        for w in prov.get("windows") or []:
            if not isinstance(w, dict) or not isinstance(w.get("label"), str):
                continue
            remaining = _percent(w.get("remaining_percent"))
            if remaining is None:
                used = _percent(w.get("used_percent"))
                remaining = None if used is None else 100.0 - used
            win = Window(slug, w["label"], remaining, parse_reset(w.get("reset_text"), fetched))
            windows[win.key] = win
    return Snapshot(windows, fetched, ok=True, providers_failed=failed)


def parse_rules(raw: Any) -> list[Rule]:
    """Validate rules strictly: a bad rule raises instead of being half-applied."""
    if not isinstance(raw, list):
        raise ValueError("rules must be a list")
    rules, seen = [], set()
    for i, r in enumerate(raw):
        if not isinstance(r, dict):
            raise ValueError(f"rule {i} is not an object")
        for k in ("id", "provider", "window"):
            if not isinstance(r.get(k), str) or not r[k].strip():
                raise ValueError(f"rule {i} needs a non-empty '{k}'")
        model = r.get("model")
        if not isinstance(model, dict) or not isinstance(model.get("default"), str) \
                or not isinstance(model.get("provider"), str) or not model["default"] or not model["provider"]:
            raise ValueError(f"rule {r['id']}: model needs 'default' and 'provider'")
        if r["id"] in seen:
            raise ValueError(f"duplicate rule id {r['id']}")
        seen.add(r["id"])
        req = r.get("require") or []
        if not isinstance(req, list) or not all(isinstance(x, str) for x in req):
            raise ValueError(f"rule {r['id']}: require must be a list of window labels")
        effort = r.get("effort")
        if effort is not None and effort not in VALID_EFFORTS:
            raise ValueError(f"rule {r['id']}: effort must be one of {sorted(VALID_EFFORTS)}")
        priority = r.get("priority", 100)
        if isinstance(priority, bool) or not isinstance(priority, int):
            raise ValueError(f"rule {r['id']}: priority must be an integer")
        rules.append(Rule(id=r["id"], provider=r["provider"], window=r["window"], model=dict(model),
                          require=list(req), effort=effort, priority=priority,
                          enabled=bool(r.get("enabled", True))))
    return rules


# ── selection ────────────────────────────────────────────────────────────────────────────────

def explain(rule: Rule, snap: Snapshot, settings: dict, now: datetime,
            skip: dict[str, str]) -> tuple[Optional[Candidate], str]:
    """(candidate, "") when the rule's window may start a boost, else (None, why-not)."""
    s = settings
    if not rule.enabled:
        return None, "rule disabled"
    win = snap.windows.get(rule.window_key)
    if win is None:
        return None, "window not reported"
    if win.remaining is None:
        return None, "remaining quota unknown"
    if win.reset_at is None:
        return None, "reset time unknown"
    left = (win.reset_at - now).total_seconds() / 3600
    if left <= 0:
        return None, "reset time has passed (stale data)"
    if left > s["horizon_hours"]:
        return None, f"resets in {left:.1f} h (> {s['horizon_hours']} h)"
    if left * 60 < s["min_minutes_left"]:
        return None, f"only {left * 60:.0f} min left"
    if win.remaining < s["min_start_remaining"]:
        return None, f"{win.remaining:.0f}% left (< {s['min_start_remaining']:g}%)"
    for label in rule.require:
        req = snap.windows.get(f"{rule.provider}|{label}")
        if req is None or req.remaining is None:
            return None, f"required window '{label}' unknown"
        if req.remaining <= s["exhausted_at"]:
            return None, f"required window '{label}' exhausted"
    skipped = skip.get(rule.window_key)
    if skipped and abs(datetime.fromisoformat(skipped) - win.reset_at) < timedelta(
            minutes=s["reset_jump_minutes"]):
        return None, "already boosted or declined this cycle"
    return Candidate(rule, win, left), ""


def best_candidate(rules: list[Rule], snap: Snapshot, settings: dict, now: datetime,
                   skip: dict[str, str], exclude: Optional[str] = None) -> Optional[Candidate]:
    cands = []
    for rule in rules:
        if rule.id == exclude:
            continue
        cand, _ = explain(rule, snap, settings, now, skip)
        if cand:
            cands.append(cand)
    # Use-it-or-lose-it: soonest reset first; then rule priority; then most quota left.
    cands.sort(key=lambda c: (c.window.reset_at, c.rule.priority, -(c.window.remaining or 0)))
    return cands[0] if cands else None


def data_is_fresh(snap: Optional[Snapshot], settings: dict, now: datetime) -> bool:
    if snap is None or not snap.ok or snap.fetched_at is None:
        return False
    age = (now - snap.fetched_at).total_seconds() / 60
    return -5 <= age <= settings["max_data_age_minutes"]


def end_reason(active: dict, rules: list[Rule], snap: Optional[Snapshot], settings: dict,
               now: datetime) -> str:
    """Why the active boost must end, or "" to keep it. Time-based checks work with no data."""
    reset_at = datetime.fromisoformat(active["reset_at"])
    if now >= reset_at:
        return "window reset"
    rule = next((r for r in rules if r.id == active["rule_id"]), None)
    if rule is None or not rule.enabled:
        return "rule removed or disabled"
    if not data_is_fresh(snap, settings, now):
        return ""  # can't judge exhaustion from stale data; the reset-time check above still runs
    win = snap.windows.get(rule.window_key)
    if win is None:
        if rule.provider in snap.providers_failed:
            return ""  # provider read failed this time; not evidence the window is gone
        missing_since = active.get("missing_since")
        if missing_since and (now - datetime.fromisoformat(missing_since)) >= timedelta(
                minutes=settings["missing_grace_minutes"]):
            return "window no longer reported"
        return ""
    if win.reset_at and win.reset_at - reset_at >= timedelta(minutes=settings["reset_jump_minutes"]):
        # A later reset time alone can be coarse relative text drifting ("resets in 5h" read an
        # hour apart). A real reset also refills the allowance, so require that when it is known.
        start = active.get("remaining_at_start")
        if win.remaining is None or win.remaining >= 90 or (
                isinstance(start, (int, float)) and win.remaining > start + 10):
            return "window reset"
    if win.remaining is not None and win.remaining <= settings["exhausted_at"]:
        return "quota exhausted"
    for label in rule.require:
        req = snap.windows.get(f"{rule.provider}|{label}")
        if req is not None and req.remaining is not None and req.remaining <= settings["exhausted_at"]:
            return f"required window '{label}' exhausted"
    return ""


def models_equal(a: Any, b: Any) -> bool:
    """Compare model sections on the keys that pick the route; ignores key order/extra None."""
    if not isinstance(a, dict) or not isinstance(b, dict):
        return a == b
    keys = {"default", "model", "provider", "base_url", "api_mode"}
    norm = lambda d: {k: d.get(k) for k in keys if d.get(k) not in (None, "")}
    return norm(a) == norm(b)


def decide(state: dict, current_model: Any, rules: list[Rule], snap: Optional[Snapshot],
           settings: dict, now: datetime) -> Decision:
    active = state.get("active")
    skip = state.get("skip", {})
    if active:
        if not models_equal(current_model, active["applied_model"]):
            return Decision("abandon", "main model was changed outside the booster; leaving it alone")
        if state.get("paused"):
            return Decision("revert", "paused", end_reason="paused")
        why = end_reason(active, rules, snap, settings, now)
        if not why:
            return Decision("none", f"boosting {active['rule_id']}")
        nxt = best_candidate(rules, snap, settings, now, skip, exclude=active["rule_id"]) \
            if data_is_fresh(snap, settings, now) else None
        if nxt:
            return Decision("switch", f"{why}; next expiring quota is {nxt.rule.id}", nxt, end_reason=why)
        return Decision("revert", why, end_reason=why)
    if state.get("paused"):
        return Decision("none", "paused")
    if not data_is_fresh(snap, settings, now):
        return Decision("none", "usage data unavailable or stale; not starting a boost")
    cand = best_candidate(rules, snap, settings, now, skip)
    if cand is None:
        return Decision("none", "no quota resets within the horizon with usable allowance")
    if models_equal(current_model, cand.rule.model) and not settings.get("boost_current_model", True):
        return Decision("none", f"{cand.rule.id} is already the main model")
    return Decision("start", f"{cand.rule.id}: {cand.window.remaining:.0f}% left, resets in "
                             f"{cand.hours_left:.1f} h", cand)


def validate_settings(settings: dict) -> None:
    """Raise ValueError for settings that would otherwise crash decide() every tick."""
    for key in NUMERIC_SETTINGS:
        v = settings.get(key)
        if isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v) or v < 0:
            raise ValueError(f"settings.{key} must be a non-negative number")
    if settings.get("effort") not in VALID_EFFORTS:
        raise ValueError(f"settings.effort must be one of {sorted(VALID_EFFORTS)}")


ACTIVE_KEYS = ("rule_id", "window_key", "reset_at", "applied_model", "model_name", "effort")


def active_is_valid(state: dict) -> bool:
    """True when there is no boost, or the boost record (and its baseline) is complete."""
    active = state.get("active")
    if active is None:
        return True
    if not isinstance(active, dict) or not all(k in active for k in ACTIVE_KEYS):
        return False
    try:
        datetime.fromisoformat(active["reset_at"])
    except (TypeError, ValueError):
        return False
    baseline = state.get("baseline")
    return isinstance(baseline, dict) and isinstance(baseline.get("model"), dict)


def prune_skip(skip: Any, now: datetime) -> dict[str, str]:
    if not isinstance(skip, dict):
        return {}
    out = {}
    for k, v in skip.items():
        try:
            if datetime.fromisoformat(v) > now:
                out[k] = v
        except (TypeError, ValueError):
            continue
    return out
