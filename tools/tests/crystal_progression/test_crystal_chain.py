"""Offline boundary tests. No Godot process, import or configuration fixture is launched."""
import contextlib
import copy
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import crystal_chain as chain
import verify_crystal as verify


def baseline():
    return json.loads((chain.ARCHIVE / "final_profile.json").read_bytes())


def report(before, depth=1, victory=True):
    after = copy.deepcopy(before)
    after["runs"] += 1
    after["wins"] += int(victory)
    after["stardust"] += 100
    after["total_loops"] += 4
    after["best_bloom"] = max(after["best_bloom"], 0.3)
    after["best_bloom_ratio_per_map"]["crystal"] = 0.3
    if victory:
        after["shards"] += 4 + depth
        after["depths"]["crystal"] = min(10, depth + 1)
    return {"mode": "earned", "depth": depth, "seed": 1126 + depth,
            "map": "crystal", "hero": "ah_ying", "completed": True, "settled": True,
            "returned_to_menu": True, "reason": "victory" if victory else "defeat",
            "victory": victory, "revives": 0, "bosses_defeated": int(victory),
            "unlock_fixture": False, "fixture_is_earned_progress": False,
            "earned_progress_chain": True, "loaded_profile": copy.deepcopy(before),
            "profile_at_start": copy.deepcopy(before), "profile_changes": {},
            "character_purchase": {"requested": "", "attempted": False},
            "earned": 100, "expected_reward": 100, "loops": 4, "max_bloom": 0.3,
            "final_arts": ["firefly"], "final_awakened": [],
            "profile_after_settlement": copy.deepcopy(after), "profile_after": after}


def ledger(count=0):
    value = {"schema": chain.SCHEMA, "mode": "earned", "map": "crystal", "target_depth": 10,
             "status": "ready", "import_verified": True, "chain_complete": False,
             "source_commit": chain.SOURCE_COMMIT,
             "seeds": list(verify.SEEDS), "limits": copy.deepcopy(chain.parent.LIMITS),
             "parent_chain_id": chain.PARENT_ID, "parent_ledger_sha256": chain.PARENT_LEDGER_SHA,
             "parent_save_sha256": chain.PARENT_SAVE_SHA, "baseline_profile": baseline(),
             "earned_profile": baseline(), "runs": []}
    for index in range(count):
        entry = result(value, index)
        value["runs"].append(entry)
        value["earned_profile"] = entry["profile_after"]
    return value


def result(value, index, victory=True):
    data = report(value["earned_profile"], index + 1, victory)
    after = verify.validate_transition(data, index + 1, value["earned_profile"])
    return {"index": index, "depth": index + 1, "seed": 1127 + index, "map": "crystal",
            "technical_ok": True, "victory": victory, "outcome": data["reason"],
            "profile_after": after}


class CrystalTests(unittest.TestCase):
    def batch(self, value, runner=None, checker=None, clock=lambda: 0.0):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "ledger.json"
            with contextlib.redirect_stdout(io.StringIO()):
                chain.execute_batch(value, path, Path("unused"), 2,
                                    runner=runner or (lambda g, v, p, i: result(v, i)),
                                    checker=checker or (lambda *a, **k: None), clock=clock)
            self.assertEqual(json.loads(path.read_bytes()), value)
        return value

    def test_parent_requires_completed_ten_real_victories(self):
        valid = json.loads((chain.ARCHIVE / "ledger.json").read_bytes())
        chain.validate_parent(valid, baseline())
        for key, value in (("status", "stopped_defeat"), ("chain_complete", False),
                           ("source_commit", "changed"), ("natural_victory_depths", [1])):
            bad = copy.deepcopy(valid); bad[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                chain.validate_parent(bad, baseline())

    def test_parent_hash_mismatch_rejected_before_snapshot(self):
        with patch.object(chain, "sha", return_value="wrong"), self.assertRaises(ValueError):
            chain.read_parent()

    def test_full_parent_payload_and_purchase_retained(self):
        before = baseline(); data = report(before)
        after = verify.validate_transition(data, 1, before)
        self.assertEqual(after["unlocked"], ["ah_ying", "hua_ling"])
        self.assertEqual(after["buildings"], before["buildings"])
        self.assertEqual((after["runs"], after["wins"]), (11, 11))
        self.assertEqual(after["depths"], {"meadow": 10, "crystal": 2})

    def test_profile_injection_wrong_map_seed_fixture_purchase_rejected(self):
        for key, value in (("map", "meadow"), ("seed", 1117), ("unlock_fixture", True),
                           ("profile_changes", {"shards": 99}),
                           ("character_purchase", {"requested": "hua_ling", "attempted": True}),
                           ("loaded_profile", {})):
            data = report(baseline()); data[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                verify.validate_transition(data, 1, baseline())

    def test_every_persistent_field_checked(self):
        for key in baseline():
            data = report(baseline()); data["profile_after"][key] = "tampered"
            with self.subTest(key=key), self.assertRaises(ValueError):
                verify.validate_transition(data, 1, baseline())

    def test_cross_map_progress_and_bloom_rejected(self):
        for field in ("depths", "best_bloom_ratio_per_map"):
            data = report(baseline())
            for name in ("profile_after", "profile_after_settlement"):
                data[name][field]["meadow"] = 0
            with self.subTest(field=field), self.assertRaises(ValueError):
                verify.validate_transition(data, 1, baseline())

    def test_discoveries_match_final_actual_art_inventory(self):
        data = report(baseline()); data["final_arts"].append("new_art")
        with self.assertRaises(ValueError):
            verify.validate_transition(data, 1, baseline())
        for name in ("profile_after", "profile_after_settlement"):
            data[name]["discoveries"].append("new_art")
        verify.validate_transition(data, 1, baseline())

    def test_readback_requires_real_crystal_depth_and_entire_payload(self):
        after = report(baseline())["profile_after"]
        probe = {"ok": True, "mode": "earned", "profile": after,
                 "menu_checks": {"crystal_depth": 2, "crystal_available": True,
                                 "hua_ling_selectable": True}}
        verify.validate_readback(probe, after)
        probe["menu_checks"]["crystal_depth"] = 1
        with self.assertRaises(ValueError): verify.validate_readback(probe, after)

    def test_two_attempts_use_fixed_seeds_and_parent_counter_baseline(self):
        calls = []
        def run(g, v, p, i):
            calls.append((i + 1, v["seeds"][i], v["earned_profile"]["wins"]))
            return result(v, i)
        value = self.batch(ledger(), run)
        self.assertEqual(calls, [(1, 1127, 10), (2, 1128, 11)])
        self.assertEqual(value["earned_profile"]["wins"], 12)

    def test_defeat_permanently_stops_without_second_attempt(self):
        value = self.batch(ledger(), lambda g, v, p, i: result(v, i, False))
        self.assertEqual(len(value["runs"]), 1)
        self.assertEqual(value["status"], "stopped_defeat")
        self.assertEqual(value["earned_profile"]["wins"], 10)
        with self.assertRaises(ValueError): chain.require_ready(value)

    def test_timeout_or_source_failure_permanently_stops(self):
        def fail(*a, **k): raise TimeoutError("no replacement run")
        for runner, checker in ((fail, None), (None, fail)):
            value = self.batch(ledger(), runner, checker)
            self.assertEqual(value["status"], "stopped_technical")
            self.assertEqual(len(value["runs"]), 1)
            with self.assertRaises(ValueError): chain.require_ready(value)

    def test_crash_leaves_durable_running_marker(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "ledger.json"
            def crash(*args):
                self.assertEqual(json.loads(path.read_bytes())["status"], "running")
                raise KeyboardInterrupt()
            with self.assertRaises(KeyboardInterrupt):
                chain.execute_batch(ledger(), path, Path("unused"), 2, runner=crash,
                                    checker=lambda *a, **k: None)
            with self.assertRaises(ValueError): chain.require_ready(json.loads(path.read_bytes()))

    def test_tenth_success_caps_at_ten_and_never_requests_eleven(self):
        value = self.batch(ledger(9))
        self.assertEqual(value["status"], "complete")
        self.assertTrue(value["chain_complete"])
        self.assertEqual(value["runs"][-1]["seed"], 1136)
        self.assertEqual(value["earned_profile"]["wins"], 20)
        self.assertEqual(value["earned_profile"]["depths"], {"meadow": 10, "crystal": 10})
        with self.assertRaises(ValueError): chain.require_ready(value)

    def test_changed_seed_gap_baseline_and_stopped_states_rejected(self):
        for mutate in (lambda v: v["seeds"].reverse(),
                       lambda v: v["runs"][0].update(depth=2),
                       lambda v: v["baseline_profile"].update(shards=999),
                       lambda v: v["earned_profile"].update(runs=1),
                       lambda v: v.update(status="running"),
                       lambda v: v.update(status="importing")):
            value = ledger(1); mutate(value)
            with self.assertRaises(ValueError): chain.require_ready(value)

    def test_insufficient_budget_does_not_shorten_attempt(self):
        ticks = iter([0.0, 400.0])
        value = self.batch(ledger(), lambda *a: self.fail("must not launch"),
                           clock=lambda: next(ticks))
        self.assertEqual(value["runs"], [])
        self.assertEqual(value["status"], "ready")

    def test_existing_child_location_cannot_be_recreated(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(chain, "REPORTS", Path(folder)), \
                patch.object(chain, "read_parent", return_value=({}, b"{}")):
            with self.assertRaises(FileExistsError): chain.prepare_offline()

    def test_prepared_state_cannot_skip_import_or_contain_attempts(self):
        value = ledger(); value.update(status="prepared", import_verified=False)
        chain.require_ready(value, prepared=True)
        with self.assertRaises(ValueError): chain.require_ready(value)
        value["status"] = "ready"
        with self.assertRaises(ValueError): chain.require_ready(value)

    def test_new_driver_has_no_fixture_purchase_or_input_override(self):
        source = (chain.ROOT / verify.DRIVER).read_text(encoding="utf-8")
        self.assertTrue(source.startswith('extends "res://tools/playtest_nights.gd"'))
        self.assertNotIn('profile.set(', source)
        self.assertNotIn('unlock_character(', source)
        self.assertNotIn('func _drive(', source)
        self.assertNotIn('func _choose_upgrade(', source)
        self.assertIn('_app.call("_on_command_requested", "map", "crystal")', source)

    def test_failed_import_is_terminal_and_not_reinitialized(self):
        value = ledger(); value.update(status="prepared", import_verified=False,
                                        workspace="unused", snapshot="unused")
        with tempfile.TemporaryDirectory() as folder, \
                patch.object(chain, "check_files"), \
                patch.object(chain.parent, "isolated_environment", return_value={}), \
                patch.object(chain.parent, "run_check", side_effect=TimeoutError("import timeout")):
            path = Path(folder) / "ledger.json"
            chain.initialize_engine(value, path, Path("unused"))
            self.assertEqual(value["status"], "stopped_technical")
            with self.assertRaises(ValueError): chain.initialize_engine(value, path, Path("unused"))

    def test_offline_preparation_and_execute_flags_are_mutually_exclusive(self):
        with patch.object(chain, "prepare_offline") as prepare, self.assertRaises(ValueError):
            chain.main(["--prepare-offline", "--execute"])
        prepare.assert_not_called()

    def test_offline_resume_cannot_start_godot(self):
        with tempfile.TemporaryDirectory() as folder, patch.object(chain, "REPORTS", Path(folder)):
            path = Path(folder) / "ledger.json"; chain.save(path, ledger())
            with patch.object(chain, "initialize_engine") as init, \
                    patch.object(chain, "execute_batch") as run, contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(chain.main(["--resume", str(path)]), 0)
                init.assert_not_called(); run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
