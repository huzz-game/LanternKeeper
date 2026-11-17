"""Capture acceptance regressions; no Godot process or GPU required."""
from __future__ import annotations

import json
import os
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import capture_world_view as capture
from release_gate import verify_output


def png(width: int, height: int) -> bytes:
    def chunk(kind: bytes, data: bytes) -> bytes:
        return (struct.pack(">I", len(data)) + kind + data
                + struct.pack(">I", zlib.crc32(kind + data)))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    pixels = (b"\0" + b"\xff\0\0\xff" * width) * height
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b""))


class WorldCaptureTests(unittest.TestCase):
    def setUp(self) -> None:
        self.directory = tempfile.TemporaryDirectory(prefix="world_capture_test_")
        self.addCleanup(self.directory.cleanup)
        self.base = Path(self.directory.name)
        self.output = self.base / "output"
        self.workspace = self.base / "workspace"
        binary = self.base / "godot.exe"
        binary.write_bytes(b"test fixture, never executed")
        self.environment = {
            "GODOT_BIN": str(binary), "LANTERN_WORLD_CAPTURE_OUT": str(self.output),
            "LANTERN_WORLD_CAPTURE_RESOLUTION": "4x3",
        }

    def evidence(self, user_path: Path | None = None) -> None:
        self.output.mkdir(exist_ok=True)
        for name in capture.EXPECTED_FILES:
            (self.output / name).write_bytes(png(4, 3))
        manifest = {"resolution": [4, 3], "user_data_dir": str(
            user_path or self.workspace / "userdata/profile"),
            "captures": [{"file": name} for name in sorted(capture.EXPECTED_FILES)]}
        (self.output / "capture_manifest.json").write_text(json.dumps(manifest), encoding="utf-8")

    def test_accepts_complete_fresh_evidence_and_hashes_all_images(self) -> None:
        self.evidence()
        result = capture.validate_captures(self.output, self.workspace, 0, (4, 3))
        self.assertTrue(all(len(row["sha256"]) == 64 for row in result["captures"]))

    def test_rejects_stale_image_and_outside_profile(self) -> None:
        self.evidence(self.base / "real_profile")
        with self.assertRaisesRegex(RuntimeError, "outside"):
            capture.validate_captures(self.output, self.workspace, 0, (4, 3))
        self.evidence()
        os.utime(self.output / "tree_front.png", ns=(1, 1))
        with self.assertRaisesRegex(RuntimeError, "stale"):
            capture.validate_captures(self.output, self.workspace, 2, (4, 3))

    def test_rejects_wrong_resolution_duplicate_and_traversal(self) -> None:
        self.evidence()
        (self.output / "rock_front.png").write_bytes(png(3, 4))
        with self.assertRaisesRegex(RuntimeError, "resolution"):
            capture.validate_captures(self.output, self.workspace, 0, (4, 3))
        for name in ("world_gameplay.png", "../outside.png"):
            self.evidence()
            path = self.output / "capture_manifest.json"
            manifest = json.loads(path.read_text())
            manifest["captures"][0]["file"] = name
            path.write_text(json.dumps(manifest))
            with self.assertRaisesRegex(RuntimeError, "five distinct"):
                capture.validate_captures(self.output, self.workspace, 0, (4, 3))

    def test_existing_evidence_is_never_overwritten(self) -> None:
        self.evidence()
        old = (self.output / "world_gameplay.png").read_bytes()
        with patch.dict(os.environ, self.environment), patch.object(capture, "run_check") as run:
            with self.assertRaisesRegex(RuntimeError, "not be overwritten"):
                capture.main()
            run.assert_not_called()
        self.assertEqual(old, (self.output / "world_gameplay.png").read_bytes())

    def test_old_seeded_rng_exit_leak_fails_without_exemption(self) -> None:
        log = ("WARNING: 3 ObjectDB instances were leaked at exit\n"
               "ERROR: 1 resources still in use at exit\n"
               "Resource still in use: res://core/utils/seeded_rng.gd\n")

        def failing_run(*args, **kwargs):
            (self.output / "capture.log").write_text(log)
            verify_output(log, 0, False)

        with patch.dict(os.environ, self.environment), \
                patch.object(capture.tempfile, "mkdtemp", return_value=str(self.workspace)), \
                patch.object(capture, "run_check", side_effect=failing_run):
            self.assertEqual(capture.main(), 1)
        report = json.loads((self.output / "capture_report.json").read_text())
        self.assertFalse(report["ok"])
        self.assertEqual(len(report["raw_diagnostics"]), 3)
        self.assertEqual(report["runtime_diagnostics"], report["raw_diagnostics"])
        self.assertNotIn("known_seeded_rng_shutdown_reference", report)

    def test_timeout_preserves_failure_log_and_complete_isolation(self) -> None:
        def timed_out(name, command, env, cwd, output, **kwargs):
            self.assertEqual(kwargs, {"timeout": 90, "structured": False})
            for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "TMPDIR",
                        "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
                self.assertTrue(Path(env[key]).is_relative_to(self.workspace), key)
            (output / "capture.log").write_text("partial output\nTIMEOUT; process tree terminated\n")
            raise RuntimeError("capture timed out")

        with patch.dict(os.environ, self.environment), \
                patch.object(capture.tempfile, "mkdtemp", return_value=str(self.workspace)), \
                patch.object(capture, "run_check", side_effect=timed_out):
            self.assertEqual(capture.main(), 1)
        report = json.loads((self.output / "capture_report.json").read_text())
        self.assertFalse(report["ok"])
        self.assertIn("timed out", report["error"])
        self.assertIn("partial output", (self.output / "capture.log").read_text())


if __name__ == "__main__":
    unittest.main()
