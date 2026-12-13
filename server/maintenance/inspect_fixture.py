"""Inspect/stop ONLY a validated task fixture; no force or other target path."""

import argparse
import importlib.util
import json
import os
from pathlib import Path


def run(args):
    root = args.root.resolve(strict=True)
    proof = json.loads((root / "proof.json").read_text())
    assert (
        root.name.startswith("ares-native-maintenance-")
        and root.stat().st_uid == os.getuid()
    )
    assert (
        proof["root"] == str(root)
        and proof["proof"] == "real_native_manual_not_launchd"
    )
    home = root / "user/.hermes"
    assert (home / ".env").read_text() == "ARES_SYNTHETIC_SENTINEL=unchanged\n"
    os.environ.update(
        HOME=str(root / "user"), HERMES_HOME=str(home), PYTHONDONTWRITEBYTECODE="1"
    )
    spec = importlib.util.spec_from_file_location("artifact", args.artifact)
    assert spec and spec.loader
    runner = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(runner)
    engine = runner.Maintenance(home, runner.payload())
    host = engine.factory(home, engine.core)
    assert host.kind == "manual"
    try:
        print(json.dumps(host.snapshot(), indent=2))
        if args.plan_only:
            print(json.dumps(host.cli_plan(), indent=2))
            return
        host.idle()
        if args.stop:
            host.stop()
            host.stopped()
            print("Owned synthetic native fixture stopped by public CLI; no force.")
    except runner.Refused as error:
        print("Native fixture refused: " + str(error))
        raise


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--artifact", type=Path, required=True)
    parser.add_argument("--stop", action="store_true")
    parser.add_argument("--plan-only", action="store_true")
    run(parser.parse_args())
