"""Offline integrity tests; no Godot process or player profile is accessed."""
import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_progression import (  # noqa: E402
    RESULT, fresh_profile, parse_record, validate_readback, validate_transition, verified_profile_file,
)


def fresh():
    # Deliberately not version 2: tests must tolerate real profile schema migrations.
    return {"version": 7, "runs": 0, "wins": 0, "stardust": 0, "shards": 0,
            "total_loops": 0, "best_bloom": 0.0, "unlocked": ["ah_ying"],
            "discoveries": [], "buildings": {"lamp": 0},
            "depths": {"meadow": 1, "crystal": 1}}


def report(mode="earned", depth=1, before=None, victory=True):
    loaded = copy.deepcopy(before if before is not None else fresh())
    start = copy.deepcopy(loaded)
    changes = {}
    if mode == "fixture":
        start["depths"]["meadow"] = depth
        changes = {"depths": {"before": loaded["depths"], "after": start["depths"]}}
    settled = copy.deepcopy(start)
    settled["runs"] += 1
    settled["wins"] += int(victory)
    settled["stardust"] += 50
    settled["shards"] += 4 + depth if victory else 0
    if victory:
        settled["depths"]["meadow"] = min(10, max(start["depths"]["meadow"], depth + 1))
    return {"mode": mode, "depth": depth, "hero": "ah_ying", "map": "meadow",
            "completed": True, "settled": True, "returned_to_menu": True,
            "reason": "victory" if victory else "defeat", "victory": victory, "revives": 0,
            "bosses_defeated": int(victory), "loops": 0, "max_bloom": 0.0,
            "unlock_fixture": mode == "fixture", "earned_progress_chain": mode == "earned",
            "fixture_is_earned_progress": False, "profile_changes": changes,
            "loaded_profile": loaded, "profile_at_start": start,
            "profile_after_settlement": settled, "profile_after": copy.deepcopy(settled),
            "earned": 50, "expected_reward": 50, "character_purchase": {"attempted": False}}


class TransitionTests(unittest.TestCase):
    def test_true_progression_and_restart_continuity(self):
        first = report()
        after = validate_transition(first, "earned", 1, None)
        self.assertEqual(after["depths"]["meadow"], 2)
        second = report(depth=2, before=after)
        after_second = validate_transition(second, "earned", 2, after)
        self.assertEqual(after_second["wins"], 2)
        self.assertEqual(after_second["depths"]["meadow"], 3)

    def test_defeat_persists_but_does_not_unlock_or_grant_shards(self):
        value = report(victory=False)
        after = validate_transition(value, "earned", 1, None)
        self.assertEqual(after["depths"]["meadow"], 1)
        self.assertEqual(after["shards"], 0)
        value["profile_after_settlement"]["wins"] = 1
        with self.assertRaises(ValueError):
            validate_transition(value, "earned", 1, None)

    def test_each_fixture_depth_is_marked_synthetic(self):
        for depth in (2, 6, 8, 10):
            with self.subTest(depth=depth):
                value = report("fixture", depth)
                validate_transition(value, "fixture", depth, None)
                value["earned_progress_chain"] = True
                with self.assertRaises(ValueError):
                    validate_transition(value, "fixture", depth, None)

    def test_fixture_cannot_inject_wins_currency_or_characters(self):
        for key, bad in [("wins", 1), ("stardust", 100), ("shards", 20),
                         ("unlocked", ["ah_ying", "hua_ling"])]:
            with self.subTest(key=key):
                value = report("fixture", 8)
                value["profile_at_start"][key] = bad
                with self.assertRaises(ValueError):
                    validate_transition(value, "fixture", 8, None)

    def test_earned_chain_rejects_locked_depth_and_modified_reload(self):
        with self.assertRaises(ValueError):
            validate_transition(report(depth=8), "earned", 8, None)
        previous = validate_transition(report(), "earned", 1, None)
        value = report(depth=2, before=previous)
        value["loaded_profile"]["stardust"] += 1
        with self.assertRaises(ValueError):
            validate_transition(value, "earned", 2, previous)

    def test_purchase_uses_only_earned_shards_and_actual_cost(self):
        previous = validate_transition(report(), "earned", 1, None)
        value = report(depth=2, before=previous)
        value["character_purchase"] = {"attempted": True, "requested": "hua_ling",
                                       "succeeded": True, "cost": 8}
        value["profile_after"]["shards"] -= 8
        value["profile_after"]["unlocked"].append("hua_ling")
        validate_transition(value, "earned", 2, previous)
        value["profile_after"]["shards"] += 8
        with self.assertRaises(ValueError):
            validate_transition(value, "earned", 2, previous)

    def test_timeout_fake_victory_reward_or_duplicate_settlement_is_rejected(self):
        for field, bad in [("completed", False), ("reason", "wall_time_limit"),
                           ("bosses_defeated", 0), ("earned", 999), ("revives", 1)]:
            value = report()
            value[field] = bad
            with self.subTest(field=field), self.assertRaises(ValueError):
                validate_transition(value, "earned", 1, None)
        value = report()
        value["profile_after_settlement"]["runs"] += 1
        with self.assertRaises(ValueError):
            validate_transition(value, "earned", 1, None)

    def test_missing_duplicate_or_diagnostic_reports_fail_closed(self):
        line = RESULT + json.dumps(report())
        self.assertEqual(parse_record(line, RESULT)["depth"], 1)
        for text in ("", line + "\n" + line, line + "\nWARNING: bad state"):
            with self.assertRaises(ValueError):
                parse_record(text, RESULT)

    def test_profile_path_cannot_leave_isolated_root(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            inside = root / "user" / "game"
            inside.mkdir(parents=True)
            profile = inside / "lantern_profile.json"
            profile.write_text("{}")
            self.assertEqual(verified_profile_file(root / "user", str(inside)), profile)
            with self.assertRaises(ValueError):
                verified_profile_file(root / "other", str(inside))

    def test_schema_version_is_not_hardcoded(self):
        self.assertTrue(fresh_profile(fresh()))
        validate_transition(report(), "earned", 1, None)

    def test_saved_unlocks_must_be_selectable_after_a_real_restart(self):
        after = validate_transition(report(), "earned", 1, None)
        probe = {"ok": True, "mode": "earned", "profile": after, "menu_checks": {
            "meadow_depth": 2, "crystal_available": True, "hua_ling_selectable": False}}
        validate_readback(probe, after, "earned")
        probe["menu_checks"]["meadow_depth"] = 1
        with self.assertRaises(ValueError):
            validate_readback(probe, after, "earned")

    def test_first_save_can_materialize_zero_building_defaults(self):
        value = report()
        value["loaded_profile"]["buildings"] = {}
        value["profile_at_start"]["buildings"] = {}
        validate_transition(value, "earned", 1, None)
        value["profile_after_settlement"]["buildings"]["lamp"] = 1
        with self.assertRaises(ValueError):
            validate_transition(value, "earned", 1, None)


if __name__ == "__main__":
    unittest.main()
