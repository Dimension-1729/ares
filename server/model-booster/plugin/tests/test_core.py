import unittest
from datetime import datetime, timedelta, timezone

from model_booster import core
from tests.helpers import RULES, T0, payload

H = timedelta(hours=1)
S = dict(core.DEFAULT_SETTINGS)
RULE_OBJS = core.parse_rules(RULES)


def snap(now=T0, **kw):
    return core.parse_quota_payload(payload(now, **kw))


class ParseTests(unittest.TestCase):
    def test_reset_formats(self):
        self.assertEqual(core.parse_reset("resets in 6h 1m (2026-12-15 01:59 AEDT)", None),
                         datetime(2026, 12, 14, 14, 59, tzinfo=timezone.utc))
        self.assertEqual(core.parse_reset("resets in 1d (2026-07-01 10:00 AEST)", None),
                         datetime(2026, 7, 1, 0, 0, tzinfo=timezone.utc))
        self.assertEqual(core.parse_reset("weekly reset 2026-12-14T15:00:00+00:00; x", None),
                         datetime(2026, 12, 14, 15, 0, tzinfo=timezone.utc))
        self.assertEqual(core.parse_reset("resets in 2h 30m", T0), T0 + timedelta(hours=2, minutes=30))
        for bad in ("resets monthly", "", None, 5, "resets in 2h (2026-13-40 10:00 AEDT)"):
            self.assertIsNone(core.parse_reset(bad, None), bad)

    def test_unknown_percent_is_unknown_not_zero(self):
        p = payload(T0, codex=(50, T0 + 5 * H))
        p["providers"][0]["windows"][1]["remaining_percent"] = float("nan")
        p["providers"][0]["windows"][1]["used_percent"] = "x"
        w = core.parse_quota_payload(p).windows["openai-codex|Personal (me@example.com) · Weekly"]
        self.assertIsNone(w.remaining)

    def test_used_only_and_clamp(self):
        p = payload(T0, codex=(50, T0 + 5 * H))
        w = p["providers"][0]["windows"][1]
        del w["remaining_percent"]
        w["used_percent"] = 130
        self.assertEqual(core.parse_quota_payload(p).windows[
            "openai-codex|Personal (me@example.com) · Weekly"].remaining, 0.0)

    def test_bad_payload(self):
        self.assertFalse(core.parse_quota_payload([]).ok)
        self.assertFalse(core.parse_quota_payload({"providers": None}).ok)

    def test_rule_validation(self):
        with self.assertRaises(ValueError):
            core.parse_rules([{"id": "x", "provider": "p", "window": "w", "model": {"default": "m"}}])
        with self.assertRaises(ValueError):
            core.parse_rules(RULES + RULES[:1])


class SelectionTests(unittest.TestCase):
    def test_outside_horizon_not_eligible(self):
        s = snap(codex=(80, T0 + 25 * H))
        c, why = core.explain(RULE_OBJS[0], s, S, T0, {})
        self.assertIsNone(c)
        self.assertIn("> 24", why)

    def test_inside_horizon_eligible(self):
        c, _ = core.explain(RULE_OBJS[0], snap(codex=(80, T0 + 23 * H)), S, T0, {})
        self.assertIsNotNone(c)

    def test_low_remaining_and_too_little_time(self):
        self.assertIsNone(core.explain(RULE_OBJS[0], snap(codex=(4, T0 + 5 * H)), S, T0, {})[0])
        self.assertIsNone(core.explain(RULE_OBJS[0], snap(codex=(80, T0 + timedelta(minutes=10))),
                                       S, T0, {})[0])

    def test_required_window_exhausted(self):
        c, why = core.explain(RULE_OBJS[1], snap(kimi=(60, T0 + 5 * H), kimi5h=0), S, T0, {})
        self.assertIsNone(c)
        self.assertIn("5h limit", why)

    def test_soonest_reset_wins_then_priority(self):
        s = snap(codex=(50, T0 + 3 * H), kimi=(90, T0 + 10 * H))
        self.assertEqual(core.best_candidate(RULE_OBJS, s, S, T0, {}).rule.id, "codex-personal")
        same = T0 + 5 * H
        s = snap(codex=(50, same), kimi=(90, same))
        self.assertEqual(core.best_candidate(RULE_OBJS, s, S, T0, {}).rule.id, "kimi-monthly")

    def test_skip_tolerates_small_reset_drift(self):
        s = snap(codex=(50, T0 + 5 * H))
        skip = {RULE_OBJS[0].window_key: (T0 + 5 * H + timedelta(minutes=2)).isoformat()}
        self.assertIsNone(core.explain(RULE_OBJS[0], s, S, T0, skip)[0])
        skip = {RULE_OBJS[0].window_key: (T0 - 7 * 24 * H).isoformat()}
        self.assertIsNotNone(core.explain(RULE_OBJS[0], s, S, T0, skip)[0])


class DecideTests(unittest.TestCase):
    base = {"default": "fable", "provider": "claude"}

    def active_state(self, reset_at, rule=0):
        r = RULE_OBJS[rule]
        return {"active": {"rule_id": r.id, "window_key": r.window_key, "reset_at": reset_at.isoformat(),
                           "applied_model": r.model, "model_name": r.model_name, "effort": "high"},
                "baseline": {"model": self.base}}

    def test_idle_starts_on_fresh_data(self):
        d = core.decide({}, self.base, RULE_OBJS, snap(codex=(50, T0 + 5 * H)), S, T0)
        self.assertEqual(d.action, "start")

    def test_stale_or_failed_data_never_starts(self):
        s = snap(codex=(50, T0 + 5 * H))
        self.assertEqual(core.decide({}, self.base, RULE_OBJS, s, S, T0 + 30 * timedelta(minutes=1)).action,
                         "none")
        self.assertEqual(core.decide({}, self.base, RULE_OBJS, core.Snapshot({}, None, ok=False), S, T0).action,
                         "none")

    def test_paused_idle_does_nothing(self):
        self.assertEqual(core.decide({"paused": True}, self.base, RULE_OBJS,
                                     snap(codex=(50, T0 + 5 * H)), S, T0).action, "none")

    def test_reset_time_reached_reverts_even_without_data(self):
        st = self.active_state(T0 + 5 * H)
        d = core.decide(st, RULE_OBJS[0].model, RULE_OBJS, None, S, T0 + 5 * H)
        self.assertEqual((d.action, d.end_reason), ("revert", "window reset"))

    def test_keeps_boost_on_stale_data_before_reset(self):
        st = self.active_state(T0 + 5 * H)
        self.assertEqual(core.decide(st, RULE_OBJS[0].model, RULE_OBJS, None, S, T0 + H).action, "none")

    def test_exhausted_reverts(self):
        st = self.active_state(T0 + 5 * H)
        d = core.decide(st, RULE_OBJS[0].model, RULE_OBJS, snap(codex=(0.5, T0 + 5 * H)), S, T0)
        self.assertEqual(d.end_reason, "quota exhausted")

    def test_reset_jump_detected(self):
        st = self.active_state(T0 + 5 * H)
        d = core.decide(st, RULE_OBJS[0].model, RULE_OBJS, snap(codex=(100, T0 + 7 * 24 * H)), S, T0)
        self.assertEqual(d.end_reason, "window reset")

    def test_exhausted_switches_to_next_candidate(self):
        st = self.active_state(T0 + 5 * H)
        s = snap(codex=(0, T0 + 5 * H), kimi=(70, T0 + 20 * H))
        d = core.decide(st, RULE_OBJS[0].model, RULE_OBJS, s, S, T0)
        self.assertEqual((d.action, d.candidate.rule.id), ("switch", "kimi-monthly"))

    def test_user_change_abandons(self):
        st = self.active_state(T0 + 5 * H)
        d = core.decide(st, {"default": "other", "provider": "x"}, RULE_OBJS,
                        snap(codex=(50, T0 + 5 * H)), S, T0)
        self.assertEqual(d.action, "abandon")

    def test_paused_active_reverts(self):
        st = {**self.active_state(T0 + 5 * H), "paused": True}
        d = core.decide(st, RULE_OBJS[0].model, RULE_OBJS, snap(codex=(50, T0 + 5 * H)), S, T0)
        self.assertEqual(d.action, "revert")

    def test_missing_window_needs_grace_and_ignores_failed_provider(self):
        st = self.active_state(T0 + 5 * H)
        s = snap(codex=None)
        self.assertEqual(core.decide(st, RULE_OBJS[0].model, RULE_OBJS, s, S, T0).action, "none")
        st["active"]["missing_since"] = (T0 - 31 * timedelta(minutes=1)).isoformat()
        self.assertEqual(core.decide(st, RULE_OBJS[0].model, RULE_OBJS, s, S, T0).end_reason,
                         "window no longer reported")
        s = snap(codex=None, failed=("openai-codex",))
        self.assertEqual(core.decide(st, RULE_OBJS[0].model, RULE_OBJS, s, S, T0).action, "none")

    def test_removed_rule_reverts(self):
        st = self.active_state(T0 + 5 * H)
        d = core.decide(st, RULE_OBJS[0].model, RULE_OBJS[1:], snap(codex=(50, T0 + 5 * H)), S, T0)
        self.assertEqual(d.end_reason, "rule removed or disabled")


if __name__ == "__main__":
    unittest.main()
