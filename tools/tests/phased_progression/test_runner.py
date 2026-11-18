"""Real Python subprocesses only. No engine, game simulation or profile access."""
import os
from pathlib import Path
import sys
import tempfile
import unittest

from protocol import Limits
from runner import run_supervised

CHILD = '''
import json, os, sys, time
mode = sys.argv[1]
def emit(event, **values):
    print("LK_PHASE " + json.dumps(dict(protocol="lantern_phased_watchdog_v1",
          attempt_id=os.environ["LK_PHASE_ATTEMPT_ID"], event=event, **values)), flush=True)
if mode == "startup_hang":
    time.sleep(30)
elapsed = 139999000 if mode == "gameplay_hang" else 0
emit("ready", engine_usec=1 + elapsed, game_started_usec=1, gameplay_limit_usec=140000000)
if mode == "gameplay_hang":
    time.sleep(30)
reason = "defeat" if mode == "defeat" else "victory"
emit("finished", engine_usec=90000001, reason=reason, completed=True)
print("PROGRESSION_RESULT " + json.dumps(dict(reason=reason, completed=True,
      victory=reason == "victory")), flush=True)
if mode == "shutdown_hang":
    time.sleep(30)
if mode == "diagnostic":
    print("SCRIPT ERROR: synthetic failure", file=sys.stderr, flush=True)
if mode == "nonzero":
    sys.exit(3)
'''


class RunnerTests(unittest.TestCase):
    def run_child(self, mode: str, limits: Limits = Limits(startup=5.0)) -> dict:
        with tempfile.TemporaryDirectory(prefix="lk_phased_offline_") as temporary:
            path = Path(temporary)
            evidence = run_supervised([sys.executable, "-u", "-c", CHILD, mode],
                                      path, dict(os.environ), path / "evidence", "attempt_1", limits)
            self.assertIsNone(evidence["cleanup_error"])
            self.assertLess(evidence["elapsed"], 15.0)
            self.assertTrue(Path(evidence["stdout"]).is_file())
            self.assertTrue(Path(evidence["stderr"]).is_file())
            return evidence

    def test_successful_synthetic_lifecycle(self):
        evidence = self.run_child("victory")
        self.assertTrue(evidence["technical_ok"])
        self.assertFalse(evidence["progression_validated"])

    def test_defeat_remains_defeat(self):
        evidence = self.run_child("defeat")
        self.assertTrue(evidence["technical_ok"])
        self.assertFalse(evidence["application_result"]["victory"])

    def test_startup_hang_kills_and_returns(self):
        evidence = self.run_child("startup_hang", Limits(startup=0.2))
        self.assertEqual(evidence["failure"], "startup_timeout")

    def test_gameplay_hang_kills_and_returns(self):
        evidence = self.run_child("gameplay_hang", Limits(startup=5.0, delivery_grace=0.05))
        self.assertEqual(evidence["failure"], "gameplay_timeout")

    def test_shutdown_hang_kills_and_returns(self):
        evidence = self.run_child("shutdown_hang", Limits(startup=5.0, shutdown=0.1))
        self.assertEqual(evidence["failure"], "shutdown_timeout")
        self.assertTrue(evidence["application_result"]["victory"])
        self.assertFalse(evidence["technical_ok"])

    def test_stderr_error_cannot_pass_on_zero_exit(self):
        evidence = self.run_child("diagnostic")
        self.assertTrue(evidence["failure"].startswith("engine_diagnostic:"))

    def test_nonzero_cannot_pass(self):
        evidence = self.run_child("nonzero")
        self.assertFalse(evidence["technical_ok"])
        self.assertEqual(evidence["exit_code"], 3)

    def test_existing_attempt_directory_is_never_overwritten(self):
        with tempfile.TemporaryDirectory(prefix="lk_phased_offline_") as temporary:
            path = Path(temporary)
            with self.assertRaises(FileExistsError):
                run_supervised([sys.executable, "-c", "raise SystemExit(99)"], path,
                               dict(os.environ), path, "attempt_1")


if __name__ == "__main__":
    unittest.main()
