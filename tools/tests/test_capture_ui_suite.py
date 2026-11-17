"""Capture subprocess failure paths without Godot or the real user profile."""
import os
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import capture_ui_suite


class CaptureRunnerTests(unittest.TestCase):
    def test_clean_process_preserves_output(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / "engine.log"
            result = capture_ui_suite.run(
                [sys.executable, "-c", "print('captured frame')"], dict(os.environ), log, 10)
            self.assertIn("captured frame", result)
            self.assertEqual(result, log.read_text(encoding="utf-8"))

    def test_zero_exit_with_shader_error_is_rejected_and_retained(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / "engine.log"
            with self.assertRaises(RuntimeError):
                capture_ui_suite.run([sys.executable, "-c",
                    "print('SHADER ERROR: invalid shader fixture')"], dict(os.environ), log, 10)
            self.assertIn("invalid shader fixture", log.read_text(encoding="utf-8"))

    def test_timeout_retains_partial_output(self):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / "engine.log"
            with self.assertRaises(RuntimeError):
                capture_ui_suite.run([sys.executable, "-c",
                    "import time; print('before stall', flush=True); time.sleep(20)"],
                    dict(os.environ), log, 1)
            output = log.read_text(encoding="utf-8")
            self.assertIn("before stall", output)
            self.assertIn("TIMEOUT", output)


if __name__ == "__main__":
    unittest.main()
