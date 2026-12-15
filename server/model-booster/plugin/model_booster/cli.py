"""model-booster CLI.  python -m model_booster.cli <tick|status|pause|resume|events> [--now ISO]

HERMES_HOME selects the environment (default ~/.hermes). Exit codes: 0 ok, 1 error, 75 busy.
"""
from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone

from . import runtime


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(prog="model-booster")
    ap.add_argument("command", choices=["tick", "status", "pause", "resume", "events", "mode"])
    ap.add_argument("value", nargs="?", help="for `mode`: observe or active")
    ap.add_argument("--now", help="ISO time to evaluate at (tests / simulations)")
    ap.add_argument("--limit", type=int, default=20)
    a = ap.parse_args(argv)
    home = runtime.hermes_home()
    if a.command == "tick":
        now = datetime.fromisoformat(a.now).astimezone(timezone.utc) if a.now else None
        try:
            status = runtime.tick(now=now, home=home)
        except runtime.Busy as e:
            print(str(e), file=sys.stderr)
            return 75
        print(json.dumps({"decision": status["last_decision"], "main_model": status["main_model"],
                          "active": status["active"], "error": status["error"]}, indent=2))
        return 1 if status["error"] else 0
    if a.command in {"pause", "resume"}:
        runtime.set_paused(a.command == "pause", home)
        print(json.dumps({"paused": a.command == "pause"}))
        return 0
    if a.command == "mode":
        if a.value not in {"observe", "active"}:
            print("usage: model-booster mode observe|active", file=sys.stderr)
            return 1
        path = runtime.data_dir(home) / "settings.json"
        raw = runtime._read_json(path, None)
        if not isinstance(raw, dict):
            print(f"{path} missing or invalid", file=sys.stderr)
            return 1
        raw.setdefault("settings", {})["mode"] = a.value
        runtime._write_json(path, raw)
        runtime.load_settings(home)  # validate before reporting success
        print(json.dumps({"mode": a.value}))
        return 0
    if a.command == "events":
        print(json.dumps(runtime.read_events(a.limit, home), indent=2))
        return 0
    print(json.dumps(runtime._read_json(runtime.data_dir(home) / "status.json", {}), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
