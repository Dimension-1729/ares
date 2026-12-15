"""model-booster dashboard routes, mounted at /api/plugins/model-booster/ behind dashboard auth.

GET  /status  -> status.json + paused flag + recent events (read-only; Ares monitor)
POST /pause   -> pause; an active boost is reverted by an immediate background tick
POST /resume  -> resume; the next tick may start a boost
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

from fastapi import APIRouter

_ROOT = Path(__file__).resolve().parent.parent
if str(_ROOT) not in sys.path:
    sys.path.insert(0, str(_ROOT))

from hermes_constants import get_hermes_home  # noqa: E402
from model_booster import runtime  # noqa: E402

router = APIRouter()


def _home() -> Path:
    return Path(get_hermes_home())


def _snapshot() -> dict:
    home = _home()
    status = runtime._read_json(runtime.data_dir(home) / "status.json", None)
    return {
        "installed": True,
        "status": status if isinstance(status, dict) else None,
        "paused": runtime.is_paused(home),
        "events": runtime.read_events(20, home),
    }


def _run_tick(home: Path) -> None:
    """Apply a pause/resume now, so the response (and the phone) sees the restored model.

    Runs in a child process: the tick shells out to `hermes config set` and must not share the
    dashboard's interpreter state. Lock-guarded; if the launchd tick holds the lock (exit 75) the
    change still lands on that run or the next one.
    """
    # The dashboard runs with -I and adds Hermes's dependency environment to sys.path at runtime,
    # so a child interpreter inherits none of it. Hand the parent's path over explicitly.
    env = {**os.environ, "HERMES_HOME": str(home),
           "PYTHONPATH": os.pathsep.join([str(_ROOT), *(p for p in sys.path if p)])}
    try:
        subprocess.run([sys.executable, "-m", "model_booster.cli", "tick"], cwd=str(_ROOT), env=env,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=50)
    except subprocess.TimeoutExpired:
        pass


@router.get("/status")
def status() -> dict:
    return _snapshot()


@router.post("/pause")
def pause() -> dict:
    home = _home()
    runtime.set_paused(True, home)
    _run_tick(home)
    return {"ok": True, **_snapshot()}


@router.post("/resume")
def resume() -> dict:
    home = _home()
    runtime.set_paused(False, home)
    _run_tick(home)
    return {"ok": True, **_snapshot()}
