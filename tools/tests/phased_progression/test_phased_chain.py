"""Unit and optional Godot-engine lifecycle tests for phased_chain.py."""
from __future__ import annotations

import contextlib
import copy
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import phased_chain as chain


def fresh_profile() -> dict:
    return {
        "version": 3,
        "stardust": 0,
        "shards": 0,
        "runs": 0,
        "wins": 0,
        "total_loops": 0,
        "best_bloom": 0.0,
        "best_bloom_ratio_per_map": {"meadow": 0.0, "crystal": 0.0},
        "buildings": {
            "lamp_shop": 0, "glass_house": 0, "oil_mill": 0, "clinic": 0,
            "greenhouse": 0, "observatory": 0, "workshop": 0, "bell_tower": 0,
        },
        "unlocked": ["ah_ying"],
        "discoveries": [],
        "depths": {"meadow": 1, "crystal": 1},
    }


def make_meadow_report(before: dict | None, depth: int, victory: bool = True) -> dict:
    loaded = copy.deepcopy(before) if before is not None else fresh_profile()
    settled = copy.deepcopy(loaded)
    settled["runs"] += 1
    settled["wins"] += int(victory)
    settled["stardust"] += 60
    settled["total_loops"] += 3
    settled["best_bloom"] = max(settled["best_bloom"], 0.35)
    settled["best_bloom_ratio_per_map"]["meadow"] = max(
        settled["best_bloom_ratio_per_map"]["meadow"], 0.35
    )
    if victory:
        settled["shards"] += 4 + depth
        settled["depths"]["meadow"] = min(10, max(settled["depths"]["meadow"], depth + 1))
    after = copy.deepcopy(settled)
    purchase: dict = {"requested": "hua_ling", "attempted": False}
    if victory and "hua_ling" not in after["unlocked"] and after["shards"] >= 8:
        purchase = {"requested": "hua_ling", "attempted": True, "succeeded": True,
                    "cost": 8, "already_owned": False}
        after["shards"] -= 8
        after["unlocked"].append("hua_ling")
    return {
        "mode": "earned", "depth": depth, "seed": 1116 + depth,
        "hero": "ah_ying", "map": "meadow", "completed": True, "settled": True,
        "returned_to_menu": True, "reason": "victory" if victory else "defeat",
        "victory": victory, "revives": 0, "bosses_defeated": int(victory),
        "unlock_fixture": False, "earned_progress_chain": True,
        "fixture_is_earned_progress": False,
        "loaded_profile": loaded, "profile_at_start": copy.deepcopy(loaded),
        "profile_changes": {}, "earned": 60, "expected_reward": 60,
        "loops": 3, "max_bloom": 0.35,
        "profile_after_settlement": settled, "character_purchase": purchase,
        "profile_after": after,
    }


def make_crystal_report(before: dict, depth: int, victory: bool = True) -> dict:
    after = copy.deepcopy(before)
    after["runs"] += 1
    after["wins"] += int(victory)
    after["stardust"] += 95
    after["total_loops"] += 4
    after["best_bloom"] = max(after["best_bloom"], 0.42)
    after["best_bloom_ratio_per_map"]["crystal"] = max(
        after["best_bloom_ratio_per_map"]["crystal"], 0.42
    )
    if victory:
        after["shards"] += 4 + depth
        after["depths"]["crystal"] = min(10, depth + 1)
    if "firefly" not in after["discoveries"]:
        after["discoveries"].append("firefly")
    return {
        "mode": "earned", "depth": depth, "seed": 1126 + depth,
        "hero": "ah_ying", "map": "crystal", "completed": True, "settled": True,
        "returned_to_menu": True, "reason": "victory" if victory else "defeat",
        "victory": victory, "revives": 0, "bosses_defeated": int(victory),
        "unlock_fixture": False, "earned_progress_chain": True,
        "fixture_is_earned_progress": False,
        "loaded_profile": copy.deepcopy(before), "profile_at_start": copy.deepcopy(before),
        "profile_changes": {}, "character_purchase": {"requested": "", "attempted": False},
        "earned": 95, "expected_reward": 95, "loops": 4, "max_bloom": 0.42,
        "final_arts": ["firefly"], "final_awakened": [],
        "profile_after_settlement": copy.deepcopy(after), "profile_after": after,
    }


def synthetic_ledger(chain_mode: str = "fresh_twenty") -> dict:
    is_mig = chain_mode == "crystal_migration"
    base_prof = None
    parent_ev = None
    if is_mig:
        archive = chain.ROOT / "docs/reviews/2026_11_18_strict_earned_batch_05"
        base_prof = json.loads((archive / "final_profile.json").read_bytes())
        parent_ev = {
            "parent_ledger_sha256": chain.sha_file(archive / "ledger.json"),
            "parent_save_sha256": chain.sha_file(archive / "final_profile.json"),
        }
    return {
        "schema": chain.SCHEMA,
        "chain_id": "unit_chain_01",
        "mode": "earned",
        "chain_mode": chain_mode,
        "cross_version_parent": is_mig,
        "from_zero_final_build": not is_mig,
        "total_stages": 10 if is_mig else 20,
        "status": "ready",
        "import_verified": True,
        "chain_complete": False,
        "runs": [],
        "natural_victory_stages": [],
        "baseline_profile": copy.deepcopy(base_prof),
        "earned_profile": copy.deepcopy(base_prof),
        "parent_evidence": parent_ev,
        "limits": copy.deepcopy(chain.CHAIN_LIMITS),
        "workspace": "unused_ws",
        "snapshot": "unused_snap",
        "user_workspace": "unused_user",
        "profile_path": "unused_profile",
    }


def fake_stage_entry(ledger: dict, index: int, victory: bool = True,
                     validated: bool = True) -> dict:
    spec = chain.stage_spec(ledger["chain_mode"], index)
    if spec["map"] == "meadow":
        rep = make_meadow_report(ledger["earned_profile"], spec["depth"], victory)
        after = chain.validate_meadow_transition_strict(rep, spec["depth"], ledger["earned_profile"])
    else:
        rep = make_crystal_report(ledger["earned_profile"], spec["depth"], victory)
        after = chain.crystal_verify.validate_transition(rep, spec["depth"], ledger["earned_profile"])
    return {
        "index": index,
        "map": spec["map"],
        "depth": spec["depth"],
        "seed": spec["seed"],
        "technical_ok": True,
        "progression_validated": validated,
        "victory": victory,
        "outcome": rep["reason"],
        "profile_after": after,
    }


class PhasedChainTests(unittest.TestCase):
    def test_stage_spec_fresh_twenty_and_crystal_migration(self):
        s0 = chain.stage_spec("fresh_twenty", 0)
        self.assertEqual((s0["map"], s0["depth"], s0["seed"], s0["unlock_after"]),
                         ("meadow", 1, 1117, "hua_ling"))
        s9 = chain.stage_spec("fresh_twenty", 9)
        self.assertEqual((s9["map"], s9["depth"], s9["seed"]), ("meadow", 10, 1126))
        s10 = chain.stage_spec("fresh_twenty", 10)
        self.assertEqual((s10["map"], s10["depth"], s10["seed"], s10["unlock_after"]),
                         ("crystal", 1, 1127, ""))
        s19 = chain.stage_spec("fresh_twenty", 19)
        self.assertEqual((s19["map"], s19["depth"], s19["seed"]), ("crystal", 10, 1136))
        m0 = chain.stage_spec("crystal_migration", 0)
        self.assertEqual((m0["map"], m0["depth"], m0["seed"]), ("crystal", 1, 1127))

    def test_materialize_qa_adapters_replaces_only_extends_and_creates_no_fake_uid(self):
        with tempfile.TemporaryDirectory(prefix="lk_mat_test_") as tmp:
            snap = Path(tmp) / "snap"
            target_tpl = snap / "tools/tests/phased_progression/driver.gd.template"
            target_tpl.parent.mkdir(parents=True)
            shutil.copyfile(chain.HERE / "driver.gd.template", target_tpl)
            written = chain.materialize_qa_adapters(snap)
            self.assertEqual(set(written), {chain.MEADOW_ADAPTER, chain.CRYSTAL_ADAPTER, chain.PARSE_PROBE})
            meadow_lines = (snap / chain.MEADOW_ADAPTER).read_text(encoding="utf-8").splitlines()
            crystal_lines = (snap / chain.CRYSTAL_ADAPTER).read_text(encoding="utf-8").splitlines()
            self.assertEqual(meadow_lines[0], chain.MEADOW_EXTENDS)
            self.assertEqual(crystal_lines[0], chain.CRYSTAL_EXTENDS)
            self.assertEqual(meadow_lines[1:], crystal_lines[1:])
            for rel in written:
                self.assertFalse((snap / (rel + ".uid")).exists())

    def test_fresh_twenty_advances_across_meadow_to_crystal_and_completes_at_twenty(self):
        ledger = synthetic_ledger("fresh_twenty")
        with tempfile.TemporaryDirectory(prefix="lk_chain20_") as tmp:
            path = Path(tmp) / "ledger.json"
            for _batch in range(10):
                with contextlib.redirect_stdout(io.StringIO()):
                    chain.execute_batch(
                        ledger, path, Path("unused"), 2,
                        case_runner=lambda g, l, r, i: fake_stage_entry(l, i),
                        file_checker=lambda *a, **k: None,
                    )
            self.assertTrue(ledger["chain_complete"])
            self.assertEqual(ledger["status"], "complete")
            self.assertEqual(len(ledger["runs"]), 20)
            self.assertEqual(ledger["earned_profile"]["runs"], 20)
            self.assertEqual(ledger["earned_profile"]["wins"], 20)
            self.assertEqual(ledger["earned_profile"]["depths"], {"meadow": 10, "crystal": 10})
            self.assertIn("hua_ling", ledger["earned_profile"]["unlocked"])
            with self.assertRaises(ValueError):
                chain.require_ready(ledger)

    def test_unvalidated_technical_win_cannot_advance_chain(self):
        ledger = synthetic_ledger("fresh_twenty")
        with tempfile.TemporaryDirectory(prefix="lk_unval_") as tmp:
            path = Path(tmp) / "ledger.json"
            with contextlib.redirect_stdout(io.StringIO()):
                chain.execute_batch(
                    ledger, path, Path("unused"), 2,
                    case_runner=lambda g, l, r, i: fake_stage_entry(l, i, validated=False),
                    file_checker=lambda *a, **k: None,
                )
            self.assertEqual(len(ledger["runs"]), 1)
            self.assertEqual(ledger["status"], "stopped_technical")
            self.assertIsNone(ledger["earned_profile"])

    def test_defeat_and_interruption_are_terminal(self):
        ledger = synthetic_ledger("fresh_twenty")
        with tempfile.TemporaryDirectory(prefix="lk_defeat_") as tmp:
            path = Path(tmp) / "ledger.json"
            with contextlib.redirect_stdout(io.StringIO()):
                chain.execute_batch(
                    ledger, path, Path("unused"), 2,
                    case_runner=lambda g, l, r, i: fake_stage_entry(l, i, victory=False),
                    file_checker=lambda *a, **k: None,
                )
            self.assertEqual(len(ledger["runs"]), 1)
            self.assertEqual(ledger["status"], "stopped_defeat")
            with self.assertRaises(ValueError):
                chain.require_ready(ledger)

        ledger_int = synthetic_ledger("fresh_twenty")
        with tempfile.TemporaryDirectory(prefix="lk_int_") as tmp:
            path = Path(tmp) / "ledger.json"

            def boom(*_args):
                on_disk = json.loads(path.read_text(encoding="utf-8"))
                self.assertEqual(on_disk["status"], "running")
                raise KeyboardInterrupt()

            with self.assertRaises(KeyboardInterrupt):
                chain.execute_batch(ledger_int, path, Path("unused"), 2,
                                    case_runner=boom, file_checker=lambda *a, **k: None)
            with self.assertRaises(ValueError):
                chain.require_ready(json.loads(path.read_text(encoding="utf-8")))

    def test_crystal_migration_validates_archived_meadow_parent_and_marks_cross_version(self):
        archive = chain.ROOT / "docs/reviews/2026_11_18_strict_earned_batch_05"
        p_ledger = json.loads((archive / "ledger.json").read_bytes())
        p_save = json.loads((archive / "final_profile.json").read_bytes())
        chain.validate_meadow_parent(p_ledger, p_save)

        ledger = synthetic_ledger("crystal_migration")
        self.assertTrue(ledger["cross_version_parent"])
        self.assertFalse(ledger["from_zero_final_build"])
        with tempfile.TemporaryDirectory(prefix="lk_mig_") as tmp:
            path = Path(tmp) / "ledger.json"
            with contextlib.redirect_stdout(io.StringIO()):
                chain.execute_batch(
                    ledger, path, Path("unused"), 2,
                    case_runner=lambda g, l, r, i: fake_stage_entry(l, i),
                    file_checker=lambda *a, **k: None,
                )
            self.assertEqual(len(ledger["runs"]), 2)
            self.assertEqual(ledger["earned_profile"]["wins"], 12)
            self.assertEqual(ledger["earned_profile"]["depths"], {"meadow": 10, "crystal": 3})

    def test_insufficient_batch_budget_preserves_ready_without_shortening_attempt(self):
        ledger = synthetic_ledger("fresh_twenty")
        ticks = iter([0.0, 400.0])
        with tempfile.TemporaryDirectory(prefix="lk_budget_") as tmp:
            path = Path(tmp) / "ledger.json"
            chain.execute_batch(
                ledger, path, Path("unused"), 2,
                case_runner=lambda *a: self.fail("Must not start under-budget attempt"),
                file_checker=lambda *a, **k: None,
                clock=lambda: next(ticks),
            )
            self.assertEqual(ledger["runs"], [])
            self.assertEqual(ledger["status"], "ready")
            self.assertEqual(ledger["batch_stop"], "insufficient_budget_for_phased_run_and_readback")

    def test_offline_cli_never_starts_engine(self):
        with tempfile.TemporaryDirectory(prefix="lk_cli_") as tmp:
            path = Path(tmp) / "ledger.json"
            chain.save(path, synthetic_ledger("fresh_twenty"))
            with patch.object(chain, "initialize_engine") as init, \
                    patch.object(chain, "execute_batch") as run, \
                    contextlib.redirect_stdout(io.StringIO()) as out:
                rc = chain.main(["--resume", str(path)])
                self.assertEqual(rc, 0)
                self.assertFalse(json.loads(out.getvalue())["engine_started"])
                init.assert_not_called()
                run.assert_not_called()

    @unittest.skipUnless(os.environ.get("GODOT_BIN") and Path(os.environ["GODOT_BIN"]).is_file(),
                         "Set GODOT_BIN to run real Godot phased adapter & UID integration tests")
    def test_godot_engine_materialization_uid_validate_and_readback_guard(self):
        godot = Path(os.environ["GODOT_BIN"]).resolve()
        with tempfile.TemporaryDirectory(prefix="lk_phased_eng_") as tmp:
            reports_root = Path(tmp) / "reports"
            ledger, ledger_path = chain.prepare_offline("HEAD", "fresh_twenty",
                                                        reports_root=reports_root)
            try:
                self.assertEqual(ledger["status"], "prepared")
                chain.initialize_engine(ledger, ledger_path, godot)
                self.assertEqual(ledger["status"], "ready", ledger.get("error"))
                self.assertTrue(ledger["import_verified"])
                snap = Path(ledger["snapshot"])
                for adapter in (chain.MEADOW_ADAPTER, chain.CRYSTAL_ADAPTER):
                    uid_text = (snap / (adapter + ".uid")).read_text(encoding="utf-8").strip()
                    self.assertTrue(uid_text.startswith("uid://"))

                # Phased adapter must reject readback_only=True with exit code 2.
                env = chain.cross_platform_isolated_env(Path(tmp) / "probe_user", godot)
                env["LK_PHASE_ATTEMPT_ID"] = "readback_guard_check"
                bad_opts = json.dumps({"readback_only": True, "mode": "earned", "depth": 1,
                                       "isolated_user_root": env["APPDATA"]})
                proc = subprocess.run(
                    [str(godot), "--headless", "--path", str(snap),
                     "--script", "res://" + chain.MEADOW_ADAPTER, "--", bad_opts],
                    cwd=snap, env=env, capture_output=True, text=True, timeout=30,
                )
                self.assertEqual(proc.returncode, 2)
                self.assertIn("readback_requires_original_driver", proc.stdout)
            finally:
                shutil.rmtree(ledger["workspace"], ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
