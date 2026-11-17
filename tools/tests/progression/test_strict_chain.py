"""Offline scheduler and Git-freeze tests. Never invokes Godot."""
import copy
import contextlib
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import strict_chain as chain
from test_verify_progression import report
from verify_progression import validate_transition


def ledger():
    return {"schema": chain.SCHEMA, "mode": "earned", "target_depth": 10,
            "status": "ready", "runs": [], "earned_profile": None,
            "seed_base": 1117, "snapshot": "unused_snapshot", "workspace": "unused_workspace",
            "limits": copy.deepcopy(chain.LIMITS), "chain_complete": False}


def result(index, expected, victory=True):
    value = report(depth=index + 1, before=expected, victory=victory)
    after = validate_transition(value, "earned", index + 1, expected)
    return {"index": index, "depth": index + 1, "technical_ok": True,
            "victory": victory, "outcome": "victory" if victory else "defeat",
            "profile_after": after, "character_purchase": {"attempted": False}}


def history(count):
    value = ledger()
    for index in range(count):
        entry = result(index, value["earned_profile"])
        value["runs"].append(entry)
        value["earned_profile"] = entry["profile_after"]
    return value


class StrictChainTests(unittest.TestCase):
    def run_batch(self, value, runner, attempts=2, checker=None, clock=lambda: 0.0):
        with tempfile.TemporaryDirectory(prefix="strict_chain_unit_") as temporary:
            path = Path(temporary) / "ledger.json"
            with contextlib.redirect_stdout(io.StringIO()):
                chain.execute_batch(value, path, Path("unused_godot"), attempts,
                                    case_runner=runner,
                                    source_checker=checker or (lambda *a, **kw: None), clock=clock)
            persisted = json.loads(path.read_text(encoding="utf-8"))
            self.assertEqual(value, persisted)
        return value

    def test_two_real_victories_advance_without_skipping(self):
        calls, checks = [], []
        def runner(_g, _s, _w, _r, mode, depth, seed, index, expected):
            calls.append((mode, depth, seed, expected is None))
            return result(index, expected)
        value = self.run_batch(ledger(), runner,
                              checker=lambda *a, **kw: checks.append(kw.get("check_save", True)))
        self.assertEqual(calls, [("earned", 1, 1117, True), ("earned", 2, 1118, False)])
        self.assertEqual(checks, [True, False, True, False])
        self.assertEqual(value["earned_profile"]["depths"]["meadow"], 3)
        self.assertEqual(value["status"], "ready")
        self.assertFalse(value["chain_complete"])

    def test_natural_defeat_stops_before_second_attempt_and_cannot_resume(self):
        calls = []
        def runner(*args):
            calls.append(args[5])
            return result(args[7], args[8], False)
        value = self.run_batch(ledger(), runner)
        self.assertEqual(calls, [1])
        self.assertEqual(value["status"], "stopped_defeat")
        self.assertEqual(value["earned_profile"]["wins"], 0)
        with self.assertRaises(ValueError):
            chain.require_ready(value)

    def test_defeat_on_second_attempt_never_retries_same_depth(self):
        calls = []
        def runner(*args):
            calls.append(args[5])
            return result(args[7], args[8], args[7] == 0)
        value = self.run_batch(ledger(), runner)
        self.assertEqual(calls, [1, 2])
        self.assertEqual(value["natural_victory_depths"], [1])
        self.assertEqual(value["status"], "stopped_defeat")

    def test_timeout_or_technical_failure_stops_without_replacement_seed(self):
        for throws in (False, True):
            calls = []
            def runner(*args):
                calls.append(args[6])
                if throws:
                    raise TimeoutError("existing 150-second limit")
                return {"index": args[7], "depth": args[5], "technical_ok": False,
                        "victory": False, "error": "restart failed"}
            value = self.run_batch(ledger(), runner)
            self.assertEqual(calls, [1117])
            self.assertEqual(value["status"], "stopped_technical")
            with self.assertRaises(ValueError):
                chain.require_ready(value)

    def test_interruption_leaves_durable_nonresumable_running_marker(self):
        with tempfile.TemporaryDirectory(prefix="strict_chain_unit_") as temporary:
            path = Path(temporary) / "ledger.json"
            def interrupt(*args):
                saved = json.loads(path.read_text())
                self.assertEqual(saved["status"], "running")
                self.assertEqual(saved["in_flight_depth"], 1)
                raise KeyboardInterrupt()
            with self.assertRaises(KeyboardInterrupt):
                chain.execute_batch(ledger(), path, Path("unused"), 2,
                                    case_runner=interrupt, source_checker=lambda *a, **k: None)
            with self.assertRaises(ValueError):
                chain.require_ready(json.loads(path.read_text()))

    def test_tenth_real_victory_completes_without_eleventh_attempt(self):
        calls = []
        def runner(*args):
            calls.append(args[5])
            return result(args[7], args[8])
        value = self.run_batch(history(9), runner)
        self.assertEqual(calls, [10])
        self.assertTrue(value["chain_complete"])
        self.assertEqual(value["natural_victory_depths"], list(range(1, 11)))
        with self.assertRaises(ValueError):
            chain.require_ready(value)

    def test_old_fixture_ledger_profile_injection_and_depth_gap_are_rejected(self):
        variants = []
        old = ledger(); old["schema"] = "lantern_progression_v1"; variants.append(old)
        fixture = ledger(); fixture["mode"] = "fixture"; variants.append(fixture)
        injected = ledger(); injected["earned_profile"] = {"runs": 2}; variants.append(injected)
        gap = history(1); gap["runs"][0]["depth"] = 2; variants.append(gap)
        unlocked = history(1); unlocked["earned_profile"]["depths"]["meadow"] = 8
        variants.append(unlocked)
        for value in variants:
            with self.subTest(value=value), self.assertRaises(ValueError):
                chain.require_ready(value)

    def test_source_change_stops_without_second_engine_attempt(self):
        checks, calls = [], []
        def checker(*args, **kwargs):
            checks.append(kwargs.get("check_save", True))
            if len(checks) == 2:
                raise ValueError("frozen source drift")
        def runner(*args):
            calls.append(args[5]); return result(args[7], args[8])
        value = self.run_batch(ledger(), runner, checker=checker)
        self.assertEqual(calls, [1])
        self.assertEqual(value["status"], "stopped_technical")

    def test_budget_never_shortens_run_or_readback_limits(self):
        ticks = iter([0.0, 400.0])
        def no_run(*args):
            self.fail("Not enough time for a full 150+45 attempt")
        value = self.run_batch(ledger(), no_run, clock=lambda: next(ticks))
        self.assertEqual(value["runs"], [])
        self.assertEqual(value["status"], "ready")
        self.assertIn("insufficient_budget", value["batch_stop"])
        self.assertEqual(chain.LIMITS["run_external_seconds"], 150)
        self.assertEqual(chain.LIMITS["driver_seconds"], 140)
        self.assertEqual(chain.LIMITS["restart_seconds"], 45)

    def test_offline_cli_never_prepares_or_starts_engine(self):
        with patch.object(chain, "create_chain") as create, patch.object(chain, "execute_batch") as run:
            with contextlib.redirect_stdout(io.StringIO()) as output:
                self.assertEqual(chain.main(["--commit", "pending-final-freeze"]), 0)
            self.assertFalse(json.loads(output.getvalue())["engine_started"])
            create.assert_not_called(); run.assert_not_called()

    def test_prior_save_hash_checked_before_run_not_after_legitimate_settlement(self):
        with tempfile.TemporaryDirectory(prefix="strict_chain_save_") as temporary:
            root = Path(temporary); snapshot = root / "source"; snapshot.mkdir()
            (root / "source_manifest.json").write_text("{}", encoding="utf-8")
            profile = root / "profile.json"; profile.write_bytes(b"before")
            value = history(1); value["snapshot"] = str(snapshot)
            value["runs"][-1].update(profile_path=str(profile),
                profile_sha256=hashlib.sha256(b"before").hexdigest())
            with patch.object(chain, "check_tool_version"):
                chain.check_resume_files(value, root)
                profile.write_bytes(b"after legitimate settlement")
                chain.check_resume_files(value, root, check_save=False)
                with self.assertRaises(ValueError):
                    chain.check_resume_files(value, root)

    def test_snapshot_is_exact_commit_not_live_edits_or_prior_evidence(self):
        with tempfile.TemporaryDirectory(prefix="strict_chain_git_") as temporary:
            repo = Path(temporary) / "repo"; repo.mkdir()
            subprocess.run(["git", "init", "-q", str(repo)], check=True)
            (repo / "project.godot").write_bytes(b"config_version=5\n")
            (repo / "core").mkdir(); source = repo / "core/example.gd"
            source.write_bytes(b"extends RefCounted\n")
            evidence = repo / "tools/tests/evidence/prior.json"
            evidence.parent.mkdir(parents=True); evidence.write_bytes(b'{"wins":10}\n')
            subprocess.run(["git", "-c", "core.autocrlf=false", "add", "."], cwd=repo, check=True)
            subprocess.run(["git", "-c", "user.name=OfflineTest", "-c",
                            "user.email=offline@local.invalid", "commit", "-qm", "fixture"],
                           cwd=repo, check=True)
            source.write_bytes(b"uncommitted change\n")
            (repo / "core/untracked.gd").write_bytes(b"untracked\n")
            frozen = Path(temporary) / "snapshot"
            commit, manifest = chain.snapshot_commit(repo, "HEAD", frozen)
            self.assertEqual(len(commit), 40)
            self.assertEqual((frozen / "core/example.gd").read_bytes(), b"extends RefCounted\n")
            self.assertNotIn("core/untracked.gd", manifest)
            self.assertFalse((frozen / "tools/tests/evidence/prior.json").exists())


if __name__ == "__main__":
    unittest.main()
