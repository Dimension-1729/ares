# model-booster

Use-it-or-lose-it for subscription quotas. When a watched allowance resets within 24 hours and still has quota left, the booster makes that subscription's model the Hermes main model at high reasoning effort. When the allowance runs out or resets, it switches to the next expiring allowance or restores your previous main model. Ares shows what it is doing under **Models › Quota booster**.

## How it works

Every 5 minutes, launchd (`ai.hermes.model-booster`) runs one **tick**:

1. **Read usage.** The tick fetches `GET http://127.0.0.1:8644/api/quota` (the model quotas page) and turns each window into remaining % plus an absolute reset time. Unknown values stay unknown, never zero.
2. **Pick a candidate.** A rule maps one window to a full `model:` section. A rule is eligible when its window:
   - resets within `horizon_hours` (24) but not in under 15 minutes,
   - has at least 5% left,
   - has every `require` window above 1% (Kimi's 5-hour limit, for example).

   When several are eligible, the soonest reset wins, then rule priority, then the most quota left.
3. **Decide.**

   | Situation | Action |
   |---|---|
   | Idle with a candidate | **start**: snapshot the current `model:` section and effort overrides to `state.json`, then write the rule's section |
   | Boosting and the window reset, ran out, vanished for 30 min, or its rule was removed | **switch** to the next candidate, or **revert** to the snapshot |
   | You changed the main model yourself | **abandon**: your choice stays; only the booster's own effort entry is removed, and that window is not re-boosted this cycle |
   | Paused, or settings switched to observe | **revert** |

4. **Write.** Writes go through the supported CLI, `hermes config set --force model '<json>'`, and are read back. High effort is a per-model `agent.reasoning_overrides` entry, so the global `agent.reasoning_effort` and the fallback chain are untouched.

The gateway reads `config.yaml` on each resolution, so **new** sessions pick up the change. A chat already open keeps its model until you switch it with `/model`.

### Safety

- **Observe first.** Installs start in observe mode, which only logs "would boost".
- **No new boosts on doubtful data.** Stale or failed usage data never starts a boost. An active boost still ends at its reset time even when no data arrives.
- **Unreadable config.** If `config.yaml` can't be read, the tick does nothing. A damaged `state.json` restores the saved baseline.
- **Write ordering.** State is saved before every config write. The config is re-read just before a start, so a hand edit is never overwritten.
- **Reset detection.** A later reset time counts as a reset only when the quota has also refilled (coarse "resets in 5h" text drifts).
- **One tick at a time.** A lock prevents overlapping ticks, and a pause that lands mid-tick still wins.

## Files

| Path | What |
|---|---|
| `model_booster/core.py` | Pure decision logic (no I/O, no clock) |
| `model_booster/runtime.py` | Usage source, config read/write, state, status, event log |
| `model_booster/cli.py` | `tick`, `status`, `events`, `pause`, `resume`, `mode observe/active` |
| `dashboard/plugin_api.py` | `GET /status`, `POST /pause`, `POST /resume` under `/api/plugins/model-booster/` (dashboard auth) |
| `~/.hermes/plugin-data/model-booster/` | `settings.json`, `state.json`, `status.json`, `events.jsonl`, `control.json` |

## Rules

Rules live in `~/.hermes/plugin-data/model-booster/settings.json` on the host. Each maps one quota window, by its exact label in the usage source, to a full `model:` section:

```json
{
  "settings": {"mode": "observe", "horizon_hours": 24, "effort": "high"},
  "source": {"type": "quota-page", "url": "http://127.0.0.1:8644/api/quota"},
  "rules": [
    {"id": "codex", "provider": "openai-codex", "window": "Weekly",
     "model": {"default": "gpt-6.1-sol-900k", "provider": "openai-codex"}},
    {"id": "kimi", "provider": "kimi-coding", "window": "Monthly total", "require": ["5h limit"],
     "model": {"default": "kimi-k3.1-pro", "provider": "kimi-coding"}}
  ]
}
```

Optional per rule: `require` (other windows of the same provider that must still have quota), `effort`, `priority` (lower wins a tie on reset time) and `enabled`. With no rules the booster stays idle.

## Install, switch on, remove

Ares installs and updates it over SSH (More › Server plugins › Quota booster), the same way it updates the group-chat Core: a pinned runner, a pinned host key and typed operations only. The runner installs the plugin, enables it, schedules the tick (launchd on macOS, a systemd user timer on Linux), and starts in observe mode. From the host itself:

```sh
cd ~/.hermes/plugins/model-booster
~/.hermes/hermes-agent/venv/bin/python -B -m model_booster.cli events
~/.hermes/hermes-agent/venv/bin/python -B -m model_booster.cli mode active
```

## Tests

```sh
python3 -B -m unittest discover -s tests -t .
```

The runtime tests use the real `hermes config set` and are skipped where the `hermes` CLI is missing.
